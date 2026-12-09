pragma Singleton
import QtQml

QtObject {
    property var calls: []
    property var nextReading: ({ valid: false })

    function reset() {
        calls = [];
        nextReading = ({ valid: false });
    }

    function sampleImageTone(imagePath, yFraction, heightFraction) {
        var next = calls.slice();
        next.push({
            imagePath: String(imagePath || ""),
            yFraction: Number(yFraction) || 0,
            heightFraction: Number(heightFraction) || 0
        });
        calls = next;
        return nextReading;
    }
}
