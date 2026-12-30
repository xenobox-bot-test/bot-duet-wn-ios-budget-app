import SwiftUI
import UIKit

struct AppLockGate: ViewModifier {
    @Environment(\.scenePhase) private var scenePhase
    let lock: AppLock

    func body(content: Content) -> some View {
        content
            .background(LockWindow(lock: lock, isShown: lock.hidesRecords).accessibilityHidden(true))
            .environment(lock)
            .onChange(of: scenePhase, initial: true) { _, phase in
                Task { await lock.change(to: phase) }
            }
    }
}

private struct LockWindow: UIViewRepresentable {
    let lock: AppLock
    let isShown: Bool

    func makeUIView(context: Context) -> LockWindowAnchor {
        LockWindowAnchor(lock: lock)
    }

    func updateUIView(_ anchor: LockWindowAnchor, context: Context) {
        anchor.style = context.environment.colorScheme == .dark ? .dark : .light
        anchor.isShown = isShown
    }

    static func dismantleUIView(_ anchor: LockWindowAnchor, coordinator: ()) {
        anchor.isShown = false
    }
}

private final class LockWindowAnchor: UIView {
    var style = UIUserInterfaceStyle.unspecified {
        didSet { cover?.overrideUserInterfaceStyle = style }
    }
    var isShown = false {
        didSet { update() }
    }

    private let lock: AppLock
    private var cover: UIWindow?

    init(lock: AppLock) {
        self.lock = lock
        super.init(frame: .zero)
        isUserInteractionEnabled = false
    }

    required init?(coder: NSCoder) {
        nil
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        update()
    }

    private func update() {
        guard let window, let scene = window.windowScene else { return }
        if isShown, cover == nil {
            window.endEditing(true)
            let cover = UIWindow(windowScene: scene)
            cover.windowLevel = .alert + 1
            cover.overrideUserInterfaceStyle = style
            cover.rootViewController = UIHostingController(rootView: LockView(lock: lock))
            cover.isHidden = false
            self.cover = cover
        } else if !isShown, let cover {
            cover.isHidden = true
            self.cover = nil
        }
        window.accessibilityElementsHidden = isShown
    }
}
