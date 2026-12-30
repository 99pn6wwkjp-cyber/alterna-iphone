import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255,
                  opacity: 1)
    }
}

/// Colori della web app.
enum Tema {
    static let sfondo = Color(hex: 0x0E1116)
    static let testo = Color(hex: 0xF4EFE6)
    static let tenue = Color(hex: 0x9C958A)
    static let linea = Color(hex: 0x2E3542)
    static let primo = Color(hex: 0xE6B325)
    static let primoInchiostro = Color(hex: 0x2A2108)
    static let secondo = Color(hex: 0x2F9E68)
    static let secondoInchiostro = Color(hex: 0x062216)
    static let superficie = Color(hex: 0x171B22)
    static let superficie2 = Color(hex: 0x222833)
    static let velo = Color(hex: 0x080A0E).opacity(0.72)
    static let raggio: CGFloat = 20

    static func colore(_ t: Turno) -> Color { t == .primo ? primo : secondo }
    static func inchiostro(_ t: Turno) -> Color { t == .primo ? primoInchiostro : secondoInchiostro }
}

enum Formato {
    static let italiano = Locale(identifier: "it_IT")

    static func mese(_ d: Date) -> String {
        let f = DateFormatter()
        f.locale = italiano
        f.dateFormat = "LLLL yyyy"
        let s = f.string(from: d)
        return s.prefix(1).uppercased() + s.dropFirst()
    }

    static func giornoEsteso(_ d: Date) -> String {
        let f = DateFormatter()
        f.locale = italiano
        f.dateFormat = "EEEE d MMMM"
        let s = f.string(from: d)
        return s.prefix(1).uppercased() + s.dropFirst()
    }

    static func relativo(_ d: Date, adesso: Date, _ cal: Calendar) -> String {
        if cal.isDate(d, inSameDayAs: adesso) { return "oggi" }
        if let domani = cal.date(byAdding: .day, value: 1, to: adesso), cal.isDate(d, inSameDayAs: domani) { return "domani" }
        let f = DateFormatter()
        f.locale = italiano
        f.dateFormat = "EEEE d MMMM"
        return f.string(from: d)
    }

    static func ora(_ d: Date) -> String {
        let c = Calendar.current.dateComponents([.hour, .minute], from: d)
        return LogicaTurni.oraTesto(c.hour ?? 0, c.minute ?? 0)
    }

    static func dataOra(_ d: Date) -> String {
        let f = DateFormatter()
        f.locale = italiano
        f.dateFormat = "EEEE d MMMM yyyy 'alle' HH:mm"
        return f.string(from: d)
    }
}
