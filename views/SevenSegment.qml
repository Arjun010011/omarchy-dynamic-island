import QtQuick
import QtQuick.Shapes
import "../IslandModel.js" as Model

// One digit of an LED display. The segments that are off still show, very
// faintly, the way they do behind the glass of a real one.
Item {
  id: digit

  property string value: "8"
  property color color: "white"
  // The unlit segments; transparent for none.
  property color ghost: "transparent"
  property real thickness: Math.max(2, height / 8.5)
  property real slit: Math.max(0.6, thickness * 0.14)
  // How far the top leans right, as a fraction of the height.
  property real slant: 0.09

  Shape {
    anchors.fill: parent
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
      strokeColor: "transparent"
      fillColor: digit.ghost
      PathSvg {
        path: Model.segmentPath("abcdefg", digit.width, digit.height, digit.thickness, digit.slit, digit.slant)
      }
    }

    ShapePath {
      strokeColor: "transparent"
      fillColor: digit.color
      PathSvg {
        path: Model.segmentPath(Model.segments(digit.value), digit.width, digit.height,
                                digit.thickness, digit.slit, digit.slant) || "M 0 0"
      }
    }
  }
}
