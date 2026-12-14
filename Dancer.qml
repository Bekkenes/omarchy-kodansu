import QtQuick

// One frame of the current animation, shared by the big dancer and the bar's
// mini one. A folder of PNGs is drawn one file per frame; a GIF or WebP is
// held open and stepped to the frame the service's clock is on, so both play
// at the chosen speed and stay in step.
Item {
  id: sprite

  // Folder-of-frames mode: the file for this frame.
  property url frameSource: ""
  // Animated-file mode: the GIF/WebP, and which of its frames to show.
  property bool animated: false
  property url animatedSource: ""
  property int frame: 0
  // Decode size for the PNG frames; leave unset to decode at full size.
  property size sourceSize: Qt.size(-1, -1)

  Image {
    anchors.fill: parent
    visible: !sprite.animated
    source: sprite.animated ? "" : sprite.frameSource
    sourceSize: sprite.sourceSize
    // Frames are small PNGs; decoding the next one each tick is cheaper than
    // holding every decoded frame in memory.
    cache: false
    asynchronous: false
    smooth: true
    mipmap: true
    fillMode: Image.PreserveAspectFit
  }

  AnimatedImage {
    anchors.fill: parent
    visible: sprite.animated
    source: sprite.animated ? sprite.animatedSource : ""
    // The service's clock drives the frame, so the file's own timing and the
    // speed slider don't fight.
    playing: false
    currentFrame: frameCount > 0 ? sprite.frame % frameCount : 0
    cache: false
    smooth: true
    mipmap: true
    fillMode: Image.PreserveAspectFit
  }
}
