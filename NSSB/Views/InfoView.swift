//
//  ScoreView.swift
//  NSSB
//
//  Created by Anders Munck on 01/06/2022.
//

import SwiftUI


struct InfoView: View {
    
    @Binding var menu:AppMenu
    var data:NonSmokingData
    
    var body: some View {
            ScrollView(.vertical) {
                
                VStack(alignment: .leading, spacing: 30) {
                    
                    VStack(alignment: .leading, spacing: 10) {
                        
                        Text("Cigarette breaks without smoke").font(.title)
                        
                        Text("Breaks are healthy but smoking kills you, so why not have one without the other?")
                        
                        Text("Non-Smoking Smoke Breaks let you relax, go outside, empty a coffee machine, breathe fresh air, and consider life choices without stressing your capillaries.")
                        
                        Text("Non-scientifically proven to have no impact on surgeon generals. May cause health benefits.")
                        
                    }
                    
                    
                    // The disclosure. Almost nobody reads an info panel, so
                    // the feeling of a populated courtyard survives - but the
                    // app is never making a claim it has not written down.
                    VStack(alignment: .leading, spacing: 10) {
                        
                        Text("v2.0 Update - The courtyard").font(.headline)
                        
                        Text("Strangers don't let strangers not-smoke alone!")
                        
                        Text("Everyone who has lit, is now a glowing dot in a global courtyard of non-smoking strangers. Ask for a light, and someone might light you up. Once lit, you can light anyone asking.")
                        
                        Text("As you share your moment of contemplation, you will see each other's burning cigarette, its made-up name, a country flag and whether it's day or night over there. No user names, no conversations, and no traces left after the last embers fade an hour later.")
                        
                        Text("In short, a non-socializing and ephemeral moment of contemplation for enthusiastic isolationists.")
                        
                        Text("Welcome to the courtyard.")
                        
                        Text("Oh, and I also fixed a bunch of errors and added Watch complications. Have fun!")
                        
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        
                        Text("v1.2 Update").font(.headline)
                        
                        Text("Thankyouthankyouthankyou for all your downloads and great feedback!")
                        
                        Text("New features include creating custom non-smokes and sharing them with friends, but I've also gotten rid of a few pesky bugs and hopefully made everything just a bit cooler.")
                        
                        Text("If you want to support, support a good cause, learn to code and give me a hand, or just scratch a dog behind the ear. I can be reached at nssb@nulkommafire.com.")
                        
                        Text("High fives, hip-bumps, and great breaks to all you non-smoking smoke breaking rock-stars.")
                        
                    }
                }
                .onTapGesture {
                    menu = .cigarette
                }
                .font(.body)
            }
            
            
        
        
    }
}

struct InfoView_Previews: PreviewProvider {
    static var previews: some View {
        InfoView(menu: .constant(.info), data: NonSmokingData.example)
    }
}

