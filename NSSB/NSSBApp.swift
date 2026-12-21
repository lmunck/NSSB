//
//  NSSBApp.swift
//  NSSB
//
//  Created by Anders Munck on 29/05/2022.
//

import SwiftUI

#if canImport(FirebaseCore)
import FirebaseCore
#endif

#if canImport(FirebaseAppCheck)
import FirebaseAppCheck
#endif

@main
struct NSSBApp: App {
    
    @StateObject private var model = WCSessionPhone()
    @StateObject private var presence = PresenceRepository()
    
    @Environment(\.scenePhase) var scenePhase
    
    init() {
        // Only when a project has actually been configured - see
        // firebase/README.md. Without the plist the app runs exactly as
        // before, on the simulated presence service.
        #if canImport(FirebaseCore)
        if Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") != nil {
            Self.installAppCheck()
            FirebaseApp.configure()
        }
        #endif
    }
    
    var body: some Scene {
        WindowGroup {
            ContentView()
            
            // Receive custom cigarette design from other user
                .onOpenURL { url in
                   Log.sharing.debug("URL received: \(url)")
                    if let design:CigDesign = CigDesign().decodeURL(url) {
                        self.model.data.cigDesign.widthPercentage = 0
                        withAnimation(.easeInOut(duration: 2)) {
                            self.model.data.cigDesign = design
                        }
                    }
                }
            
            // Save status if app moves to background
                .onChange(of: scenePhase) { _, newPhase in
                    if newPhase == .active {
                        model.load()

                        // One read, on coming back to the app - which is when
                        // the number is actually being looked at. It covers
                        // the moment before the first snapshot lands.
                        Task { await presence.refreshCount() }

                        // Whoever is out there, from the moment you are
                        // looking - not from the moment you light up. Safe to
                        // call every time: it attaches once, and does nothing
                        // at all until the sign-in in the task below has
                        // given it a uid.
                        Task { await presence.enterCourtyard() }
                    } else if newPhase == .inactive {
                        model.save()
                    } else if newPhase == .background {
                        model.save()

                        // Nobody is looking, so stop paying to watch.
                        presence.leaveCourtyard()
                    }
                }
            
            // Anonymous sign-in, then publish a break that was already
            // running when the app launched - at its real start time, so it
            // comes back at its true position in the burn.
                .task {
                    await presence.start()
                    if let startedAt = model.data.breakStarted, startedAt.breakIsActive {
                        await presence.breakStarted(at: startedAt, design: model.data.cigDesign)
                    }
                }
            
            // A break began or ended. Everything ends when the cigarette
            // does: the document goes and the listener detaches.
                .onChange(of: model.data.breakStarted) { _, newValue in
                    Task {
                        if let startedAt = newValue, startedAt.breakIsActive {
                            await presence.breakStarted(at: startedAt, design: model.data.cigDesign)
                        } else {
                            await presence.breakEnded()
                        }
                    }
                }
            
            // The cigarette was changed with it lit. Whoever is standing
            // beside it should be looking at the one you are holding now.
                .onChange(of: model.data.cigDesign) { _, design in
                    presence.designChanged(design)
                }
            
            // Add model to environment for entire app
                .environmentObject(model)
                .environmentObject(presence)
                
        }
    }
}

#if canImport(FirebaseAppCheck)

extension NSSBApp {

    /// Proof that whatever is talking to Firestore is this app, on a real
    /// device.
    ///
    /// The key in `GoogleService-Info.plist` is not a secret and cannot be
    /// one: it ships inside every App Store build. Anonymous auth will hand
    /// a token to anybody who asks with it. So until now the only thing
    /// between the courtyard and a script was `firestore.rules`, which is
    /// careful work but can only bound what a forged client is allowed to
    /// write - not stop it writing. App Check is the part that asks who is
    /// calling before the rules ask what they want.
    ///
    /// Must be set *before* `FirebaseApp.configure()`, or the first requests
    /// of the launch go out unattested.
    ///
    /// Nothing changes for anybody until enforcement is switched on in the
    /// Firebase console, which is deliberately not part of shipping this:
    /// see `firebase/README.md` for the order it has to happen in.
    static func installAppCheck() {

        #if targetEnvironment(simulator)
        // A simulator has neither App Attest nor DeviceCheck, so there is
        // nothing real to attest with. The debug provider prints a token on
        // first launch; it is worth nothing until it is pasted into the
        // console, and it only matters at all once enforcement is on.
        AppCheck.setAppCheckProviderFactory(AppCheckDebugProviderFactory())
        #else
        AppCheck.setAppCheckProviderFactory(NSSBAppCheckFactory())
        #endif
    }
}

/// App Attest, and only App Attest.
///
/// `DeviceCheckProvider` is the fallback for iOS 13 and earlier. This app is
/// iOS 17 and up, so there is nothing here old enough to need it and a
/// fallback would only be a branch nobody ever takes.
private final class NSSBAppCheckFactory: NSObject, AppCheckProviderFactory {

    func createProvider(with app: FirebaseApp) -> AppCheckProvider? {
        AppAttestProvider(app: app)
    }
}

#endif
