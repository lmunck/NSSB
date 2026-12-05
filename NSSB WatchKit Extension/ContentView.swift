//
//  ContentView.swift
//  NSSB WatchKit Extension
//
//  Created by Anders Munck on 29/05/2022.
//

import SwiftUI
import Combine

struct ContentView: View {
    
    @State private var menu:AppMenu = .cigarette
    @StateObject private var model = WCSessionWatch()
    @Environment(\.scenePhase) var scenePhase
    
    var body: some View {
        
        GeometryReader { geo in
            
            ZStack {
                
                Color.black.edgesIgnoringSafeArea(.all)
                
                // Everyone else who is out here, standing behind your own
                // cigarette as dots the colour of their embers. Empty until
                // the phone says otherwise - a watch cannot reach the
                // courtyard itself, and does not invent one.
                WatchCourtyardView(courtyard: model.courtyard)
                
                CigaretteView(
                    menu: $menu,
                    height: geo.size.height,
                    data: $model.data
                )
                
                // Whoever is out here with you, standing beside your own
                // cigarette. Nobody, unless the phone has said otherwise
                // and your own break is still running.
                CompanyView(
                    company: model.company,
                    mine: model.data.cigDesign,
                    yourBreak: model.data.breakStarted,
                    height: geo.size.height
                )
                
                ScoreView(breaks: model.data.breaks, costPer20: model.data.costPer20)
                
                MenuView(data: $model.data)
                
                /*Image(systemName: "circle.fill")
                    .foregroundStyle(model.connected ? Color.green : Color.red)
                    .frame(maxWidth: .infinity, maxHeight:.infinity, alignment: .topLeading)*/
            }
            .foregroundStyle(Color.foregroundInactive)
            
        }
        // Keep the local save in sync when the app leaves the screen
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .inactive || newPhase == .background {
                model.save()
            }
        }
    }
    
    
}

/// The courtyard, on a wrist.
///
/// The phone's version of this is a room you can reach into - you can tap a
/// stranger to see where they are, offer a light to somebody asking, take a
/// chair beside somebody waiting. None of that is here, and none of it is
/// missing: a watch is for the glance that tells you whether the place has
/// anybody in it, and the phone is in your other hand for everything else.
/// So there are no taps, no asks, no chairs - only who is out there.
private struct WatchCourtyardView: View {
    
    let courtyard: BreakCourtyard
    
    /// Slower than the phone's two seconds. Nothing here animates, so the
    /// only thing the clock does is retire somebody whose cigarette finished
    /// while the phone was out of touch - and ten seconds is close enough
    /// for that on a screen you look at for two.
    @State private var now: Date = .now
    private let clock = Timer.publish(every: 10, on: .main, in: .common).autoconnect()
    
    var body: some View {
        
        GeometryReader { geo in
            
            ZStack {
                
                ForEach(Courtyard.nearest(of: courtyard.standing(at: now), in: geo.size)) { guest in
                    
                    let spot = Courtyard.position(for: guest.name)
                    
                    CourtyardDot(
                        glow: guest.glow.color,
                        diameter: Courtyard.dot(in: geo.size, depth: spot.depth)
                    )
                    // Further away is dimmer, exactly as on the phone. The
                    // two screens are the same room seen from one place.
                    .opacity(0.38 + spot.depth * 0.4)
                    .position(
                        x: geo.size.width * spot.x,
                        y: geo.size.height * spot.y
                    )
                }
            }
            .animation(.easeInOut(duration: 0.6), value: courtyard.out.map(\.id))
            .allowsHitTesting(false)
        }
        .onReceive(clock) { now = $0 }
    }
}

struct ContentView_Previews: PreviewProvider {
    static var previews: some View {
        ContentView()
    }
}
