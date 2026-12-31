import SwiftUI
import AudioToolbox


enum AngleFormat {
    case d, dm, dms

    mutating func next() {
        switch self {
        case .d: self = .dm
        case .dm: self = .dms
        case .dms: self = .d
        }
    }
}

enum DistanceFormat {
    case m, ft, Nm

    mutating func next() {
        switch self {
        case .m: self = .ft
        case .ft: self = .Nm
        case .Nm: self = .m
        }
    }

    var label: String {
        switch self {
        case .m: "[m]"
        case .ft: "[ft]"
        case .Nm: "[Nm]"
        }
    }
}

enum ResultType {
    case direct, inverse
}

extension Double {
    func deg(angleFormat: AngleFormat) -> String {
        guard self.isFinite else {
            return "\(self)"
        }
        let sign = self < 0 ? "-" : "+"
        switch angleFormat {
        case .d:
            return "\(self)°"
        case .dm:
            var degrees = Int(abs(self))
            var minutes = calc.round((abs(self) - Double(degrees)) * 60, toNearest: 0.000001)
            if minutes >= 60 {
                minutes -= 60
                degrees += 1
            }
            return "\(sign)\(degrees)°\(minutes)'"
        case .dms:
            var degrees = Int(abs(self))
            let minutes = (abs(self) - Double(degrees)) * 60
            var wholeMinutes = Int(minutes)
            var seconds = calc.round((minutes - Double(wholeMinutes)) * 60, toNearest: 0.0001)
            if seconds >= 60 {
                seconds -= 60
                wholeMinutes += 1
            }
            if wholeMinutes >= 60 {
                wholeMinutes -= 60
                degrees += 1
            }
            return "\(sign)\(degrees)°\(wholeMinutes)'\(seconds)\""
        }
    }

    func dist(distanceFormat: DistanceFormat) -> String {
        guard self.isFinite else {
            return "\(self)"
        }
        switch distanceFormat {
        case .m: return "\(calc.round(self, toNearest: 0.0001)) m"
        case .ft: return "\(calc.round(self * 3.28084, toNearest: 0.001)) ft"
        case .Nm: return "\(calc.round(self * 0.000539957, toNearest: 0.000001)) Nm"
        }
    }
}

struct CalculatorResult {
    var lat1 = 0.0
    var lon1 = 0.0
    var lat2 = 0.0
    var lon2 = 0.0
    var dist12 = 0.0
    var azi12 = 0.0
    var azi22 = 0.0
    var resultType = ResultType.direct
}

struct CalculatorField {
    var label: String
    var text = ""
    var value = Double.nan
    var type: EntryType
}

@Observable
final class CalculatorModel {
    var fields = [
        CalculatorField(label: "φ₀", type: .latitude),
        CalculatorField(label: "λ₀", type: .longitude),
        CalculatorField(label: "α₁", type: .azimuth),
        CalculatorField(label: "[m]", type: .distance)
    ]
    var selectedIndex = 0
    var input = Input(type: .latitude)
    var resultLines: [String] = []
    var currentDistanceFormat = DistanceFormat.m
    var currentAngleFormat = AngleFormat.d
    var currentResult = CalculatorResult()

    var activeEntry: String { inputDisplay }
    private var inputDisplay = ""

    func tap(_ key: String) {
        click()
        if key == "↵" {
            let entry = input.put(char: Character("\n"))
            if !entry.0.isEmpty {
                fields[selectedIndex].text = entry.0
                fields[selectedIndex].value = entry.1
                input = Input(type: fields[selectedIndex].type)
                inputDisplay = ""
                resultLines = []
                selectField((selectedIndex + 1) % fields.count)
                return
            }
            guard fields.allSatisfy({ !$0.value.isNaN }) else {
                AudioServicesPlaySystemSound(1111)
                return
            }
            solve()
            return
        }

        let entry = input.put(char: Character(key == "↤" ? "⌫" : key))
        inputDisplay = entry.0
        resultLines = []
    }

    func selectNext() {
        click()
        selectField((selectedIndex + 1) % fields.count)
    }

    func selectField(_ index: Int) {
        selectedIndex = index
        input = Input(type: fields[index].type)
        inputDisplay = ""
    }

    func toggleSolution() {
        click()

        if !resultLines.isEmpty && currentResult.resultType == .direct {
            fields[0] = CalculatorField(
                label: "φ₀",
                text: currentResult.lat2.deg(angleFormat: currentAngleFormat),
                value: currentResult.lat2,
                type: .latitude
            )
            fields[1] = CalculatorField(
                label: "λ₀",
                text: currentResult.lon2.deg(angleFormat: currentAngleFormat),
                value: currentResult.lon2,
                type: .longitude
            )
            fields[2] = CalculatorField(
                label: "φ₁",
                text: currentResult.lat1.deg(angleFormat: currentAngleFormat),
                value: currentResult.lat1,
                type: .latitude
            )
            fields[3] = CalculatorField(
                label: "λ₁",
                text: currentResult.lon1.deg(angleFormat: currentAngleFormat),
                value: currentResult.lon1,
                type: .longitude
            )
            selectedIndex = 2
            input = Input(type: .latitude)
            inputDisplay = ""
            resultLines = []
            return
        }

        resultLines = []
        inputDisplay = ""
        if fields[2].type == .azimuth {
            fields[2] = CalculatorField(label: "φ₁", type: .latitude)
            fields[3] = CalculatorField(label: "λ₁", type: .longitude)
        } else {
            fields[2] = CalculatorField(label: "α₁", type: .azimuth)
            fields[3] = CalculatorField(label: currentDistanceFormat.label, type: .distance)
        }
        selectedIndex = 2
        input = Input(type: fields[selectedIndex].type)
    }

    func cycleResultFormat() {
        click()
        switch currentResult.resultType {
        case .inverse:
            currentDistanceFormat.next()
            resultLines = [
                "α₀₁ \(((currentResult.azi12 + 360).truncatingRemainder(dividingBy: 360)).deg(angleFormat: .d))",
                "σ₀₁ \(currentResult.dist12.dist(distanceFormat: currentDistanceFormat))",
                "α₀₂ \(((currentResult.azi22 + 360).truncatingRemainder(dividingBy: 360)).deg(angleFormat: .d))",
            ]
        case .direct:
            currentAngleFormat.next()
            resultLines = [
                "φ₁ \(currentResult.lat2.deg(angleFormat: currentAngleFormat))",
                "λ₁ \(currentResult.lon2.deg(angleFormat: currentAngleFormat))",
                "α₀₂ \(((currentResult.azi22 + 360).truncatingRemainder(dividingBy: 360)).deg(angleFormat: .d))",
            ]
        }
    }

    func cycleDistanceFormat() {
        guard fields[3].type == .distance else { return }
        click()
        currentDistanceFormat.next()
        fields[3].label = currentDistanceFormat.label
        resultLines = []
    }

    private func solve() {
        let a = 6378137.0
        let f = 1 / 298.257223563
        var geodesic = geod_geodesic()
        geod_init(&geodesic, a, f)
        let values = fields.map(\.value)

        if fields[2].type == .azimuth {
            let distance: Double
            switch currentDistanceFormat {
            case .m: distance = values[3]
            case .ft: distance = values[3] / 3.28084
            case .Nm: distance = values[3] / 0.000539957
            }
            var lat2 = 0.0, lon2 = 0.0, azi2 = 0.0
            geod_direct(&geodesic, values[0], values[1], values[2], distance, &lat2, &lon2, &azi2)
            currentResult = CalculatorResult(lat1: values[0], lon1: values[1], lat2: lat2, lon2: lon2, dist12: distance, azi12: values[2], azi22: azi2, resultType: .direct)
            resultLines = [
                "φ₁ \(lat2.deg(angleFormat: currentAngleFormat))",
                "λ₁ \(lon2.deg(angleFormat: currentAngleFormat))",
                "α₀₂ \(((azi2 + 360).truncatingRemainder(dividingBy: 360)).deg(angleFormat: .d))",
            ]
        } else {
            var distance = 0.0, azi1 = 0.0, azi2 = 0.0
            geod_inverse(&geodesic, values[0], values[1], values[2], values[3], &distance, &azi1, &azi2)
            currentResult = CalculatorResult(lat1: values[0], lon1: values[1], lat2: values[2], lon2: values[3], dist12: distance, azi12: azi1, azi22: azi2, resultType: .inverse)
            resultLines = [
                "α₀₁ \(((azi1 + 360).truncatingRemainder(dividingBy: 360)).deg(angleFormat: .d))",
                "σ₀₁ \(distance.dist(distanceFormat: currentDistanceFormat))",
                "α₀₂ \(((azi2 + 360).truncatingRemainder(dividingBy: 360)).deg(angleFormat: .d))",
            ]
        }
    }

    private func click() {
        AudioServicesPlaySystemSound(1104)
    }
}

struct CalculatorView: View {
    @State private var model = CalculatorModel()

    private let keypad = [
        ["7", "8", "9", "⇥"],
        ["4", "5", "6", "↨"],
        ["1", "2", "3", "↤"],
        ["0", ".", "±", "↵"]
    ]

    var body: some View {
        GeometryReader { geometry in
            VStack(spacing: 2) {
                entryPanel
                    .frame(height: geometry.size.height * 0.205)
                    .padding(.horizontal, 10)
                    .padding(.top, 8)

                resultPanel
                    .frame(height: geometry.size.height * 0.205)

                ForEach(Array(keypad.enumerated()), id: \.offset) { rowIndex, row in
                    HStack(spacing: 2) {
                        ForEach(row, id: \.self) { key in
                            keypadButton(key)
                        }
                    }
                    .frame(maxHeight: .infinity)
                }
            }
            .padding(.bottom, 2)
            .background(Color(uiColor: .systemGroupedBackground))
            .foregroundStyle(.primary)
        }
    }

    private var entryPanel: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                fieldCell(0)
                fieldCell(1)
            }
            HStack(spacing: 0) {
                fieldCell(2)
                fieldCell(3)
            }
        }
        .background(Color(uiColor: .secondarySystemGroupedBackground))
    }

    private func fieldCell(_ index: Int) -> some View {
        let field = model.fields[index]
        return HStack(spacing: 0) {
            Text(field.label)
                .frame(minWidth: 34, alignment: .center)
                .background(index == model.selectedIndex ? Color.orange : Color.clear)
                .onTapGesture {
                    if index == 3 { model.cycleDistanceFormat() }
                }
            Text(index == model.selectedIndex ? (model.activeEntry.isEmpty ? field.text : model.activeEntry) : field.text)
                .frame(maxWidth: .infinity, alignment: .leading)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
        .font(.body)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(Color.clear)
        .contentShape(Rectangle())
        .onTapGesture {
            model.selectField(index)
        }
    }

    private var resultPanel: some View {
        VStack(spacing: 0) {
            ForEach(0..<model.resultLines.count, id: \.self) { index in
                Text(model.resultLines.indices.contains(index) ? model.resultLines[index] : "")
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                    .padding(.horizontal, 12)
                    .contentShape(Rectangle())
                    .onTapGesture { model.cycleResultFormat() }
            }
        }
        .font(.body)
        .background(Color(uiColor: .secondarySystemGroupedBackground))
    }

    private func keypadButton(_ key: String) -> some View {
        Button {
            switch key {
            case "⇥": model.selectNext()
            case "↨": model.toggleSolution()
            default: model.tap(key)
            }
        } label: {
            Text(key)
                .font(.system(size: key == "." ? 18 : 25))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(["⇥", "↨", "↤", "↵"].contains(key) ? Color.orange : Color(uiColor: .secondarySystemGroupedBackground))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel(for: key))
    }

    private func accessibilityLabel(for key: String) -> String {
        switch key {
        case "⇥": "Select next field"
        case "↨": "Switch direct or inverse solution"
        case "↤": "Backspace"
        case "↵": "Enter"
        default: key
        }
    }
}
