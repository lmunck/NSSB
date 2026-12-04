//
//  CigaretteGlowDots.swift
//  NSSB
//
//  Created by Anders Munck on 24/06/2024.
//

import SwiftUI

// MARK: Cigarette Glow Dots
struct CigaretteGlowDots:View {
    
    var height: CGFloat
    var width: CGFloat
    let color:Color
    let animated: Bool
    
    @State var appeared:Bool = false
    
    var body: some View {
        
        let dots:Int = Int(height*0.5)
        
        return ZStack {
            
            if dots > 0 {
                
                ForEach((0...dots), id: \.self) { _ in
                    
                    let dotWidth = width * 0.1
                    //let offsetMin = dotWidth / 2
                    let offsetWidth  = (width  - dotWidth) / 2
                    let offsetHeight = (height - dotWidth) / 2
                    
                    CigaretteGlowDot(color: color, animated: animated)
                        .frame(width: dotWidth, height: dotWidth)
                        .blur(radius: dotWidth * 0.4)
                        .offset(x: CGFloat.random(in: -offsetWidth...offsetWidth), y: CGFloat.random(in: -offsetHeight...offsetHeight))
                        
                    
                }
            }
        }
    }
}


#Preview {
    CigaretteGlowDots(height: 50, width: 50, color: .accent, animated: true)
}


struct CigaretteGlowDot:View {
    
    @State private var appeared:Bool = false
    let color:Color
    let animated:Bool
    let animation:Animation = Animation.easeInOut(duration: 1).repeatForever(autoreverses: true)
    
    var body: some View {
        
        CigaretteGlowTriangle()
            .fill(color.opacity(appeared ? 1 : 0))
            .onAppear {
                appeared = true
            }
            .rotationEffect(Angle(degrees: Double.random(in: (0...360)) + Double(appeared ? 180 : 0)))
            .animation( animated ?
                Animation
                    .easeInOut(duration: 1).repeatForever(autoreverses: true)
                    .delay(Double.random(in: 0...3)) : .none
                , value: appeared)
    }
    
    
    
    struct CigaretteGlowTriangle: Shape {
        func path(in rect: CGRect) -> Path {
            var path = Path()

            path.move(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.minY))

            return path
        }
    }

}

// MARK: Courtyard Dot

/// One stranger in the courtyard: a dot the colour of the ember on their
/// cigarette.
///
/// This is what everybody out there is drawn as, on the phone and on the
/// wrist. It replaced a small cigarette standing at its own burn position,
/// which said more - you could see who was nearly finished - and could not be
/// drawn on a watch at all. A dot survives being tiny, and the courtyard's
/// first job is to say that somebody is out there, not how far down they are.
///
/// Deliberately not animated, unlike the ember on your own cigarette above.
/// Twenty breathing dots behind the one cigarette you are meant to be looking
/// at is a string of fairy lights, and the stillness is also what lets a
/// render test photograph a courtyard and get the same picture twice.
struct CourtyardDot: View {

    /// Their ember. The whole of what distinguishes one dot from another.
    let glow: Color

    /// The dot itself, before the halo around it. Depth decides this - the
    /// courtyard reads as a space rather than a sheet of confetti because
    /// the ones further off are smaller and dimmer.
    let diameter: CGFloat

    var body: some View {

        ZStack {

            // The air around an ember, which is most of what you actually
            // see of a cigarette in the dark at a distance.
            Circle()
                .fill(glow)
                .frame(width: diameter * 2.4, height: diameter * 2.4)
                .blur(radius: diameter * 0.85)
                .opacity(0.3)

            Circle()
                .fill(glow)
                .frame(width: diameter, height: diameter)
                .blur(radius: diameter * 0.14)
        }
        // So the halo is never clipped by whatever frame it is handed.
        .frame(width: diameter * 2.4, height: diameter * 2.4)
    }
}

#Preview {
    ZStack {
        Color.black
        HStack(spacing: 24) {
            CourtyardDot(glow: Color(hue: 0.04, saturation: 1, brightness: 1), diameter: 4)
            CourtyardDot(glow: Color(hue: 0.55, saturation: 0.8, brightness: 1), diameter: 7)
            CourtyardDot(glow: Color(hue: 0.3, saturation: 0.9, brightness: 1), diameter: 10)
        }
    }
}
