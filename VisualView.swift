import SwiftUI

struct VisualView: View {
    let theme: Theme
    var body: some View {
        ZStack {
            LinearGradient(colors: bg, startPoint: .top, endPoint: .bottom).opacity(0.85)
            RoundedRectangle(cornerRadius: 18)
                .strokeBorder(.white.opacity(0.7), lineWidth: 2)
                .frame(width: 220, height: 300)
                .overlay(liquid.padding(10))
                .shadow(radius: 8, y: 5)
        }
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .padding(16)
    }

    private var bg: [Color] {
        switch theme {
        case .matcha:     return [Color(#colorLiteral(red:0.92, green:0.97, blue:0.92, alpha:1)),
                                  Color(#colorLiteral(red:0.62, green:0.88, blue:0.49, alpha:1))]
        case .icedCoffee: return [Color(#colorLiteral(red:0.98, green:0.95, blue:0.92, alpha:1)),
                                  Color(#colorLiteral(red:0.64, green:0.53, blue:0.42, alpha:1))]
        }
    }

    private var liquid: some View {
        VStack { Spacer()
            RoundedRectangle(cornerRadius: 12)
                .fill(LinearGradient(colors: liquidColors, startPoint: .top, endPoint: .bottom))
                .overlay(RoundedRectangle(cornerRadius: 12).fill(.white.opacity(0.06)).blendMode(.screen))
                .frame(height: 180)
        }
    }

    private var liquidColors: [Color] {
        switch theme {
        case .matcha:     return [Color(#colorLiteral(red:0.62, green:0.88, blue:0.49, alpha:1)),
                                  Color(#colorLiteral(red:0.44, green:0.75, blue:0.34, alpha:1))]
        case .icedCoffee: return [Color(#colorLiteral(red:0.85, green:0.74, blue:0.58, alpha:1)),
                                  Color(#colorLiteral(red:0.69, green:0.55, blue:0.41, alpha:1))]
        }
    }
}
