//
//  SettingsView.swift
//  NSSB
//
//  Created by Anders Munck on 29/05/2022.
//

import SwiftUI

struct SettingsView: View {
    
    @Binding var menu:AppMenu
    @Binding var data:NonSmokingData
    
    var body: some View {
        ScrollView(.vertical) {
            
            VStack(spacing:30) {
                
                ReminderView(returnAction: returnAction)
                
                CourtyardSettingsView(returnAction: returnAction)
                
                SavingsView(costPer20: $data.costPer20, returnAction: returnAction)
                
                SettingsDesignView(design: $data.cigDesign, returnAction: returnAction)
            }
            
        }
    }
    
    func returnAction() {
        menu = .cigarette
    }
    
    
}

/// The one thing about the courtyard that is a preference.
///
/// Kept in UserDefaults rather than in `NonSmokingData`: it is about this
/// phone's courtyard, the watch has none, and a saved file or a share link
/// has no business carrying it.
struct CourtyardSettingsView: View {
    
    @AppStorage(PresenceRepository.autoLightKey) private var autoLight: Bool = true
    
    let returnAction: () -> Void
    
    var body: some View {
        
        VStack(alignment: .leading, spacing: 5) {
            
            Label("Courtyard", systemImage: "flame")
                .labelStyle(LabelStyleReversed())
                .font(.title)
                .onTapGesture { returnAction() }
            
            Toggle("Light anyone who asks", isOn: $autoLight)
                .font(.body)
                .tint(Color.accent)
        }
        .frame(maxWidth: .infinity)
    }
}

struct SettingsView_Previews: PreviewProvider {
    static var previews: some View {
        SettingsView(menu: .constant(.settings), data: .constant(NonSmokingData.example))
    }
}

