import SwiftUI
import AppKit

@MainActor
final class FloatingHUDController {
    private var panel: NSPanel?
    private var hostingView: NSHostingView<MicroBreakHUDView>?

    func show(manager: FocusTimerManager) {
        if panel == nil {
            let hudView = MicroBreakHUDView(manager: manager)
            let hosting = NSHostingView(rootView: hudView)
            hosting.frame = NSRect(x: 0, y: 0, width: 320, height: 84)

            let p = NSPanel(
                contentRect: NSRect(x: 0, y: 0, width: 320, height: 84),
                styleMask: [.nonactivatingPanel, .borderless],
                backing: .buffered,
                defer: false
            )
            p.isFloatingPanel = true
            p.level = .floating
            p.backgroundColor = .clear
            p.isOpaque = false
            p.hasShadow = true
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
            p.ignoresMouseEvents = false
            p.isMovableByWindowBackground = true
            p.contentView = hosting

            self.hostingView = hosting
            self.panel = p
        }

        guard let panel else { return }
        positionTopCenter(panel)
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.25
            panel.animator().alphaValue = 1
        }
    }

    func hide() {
        guard let panel else { return }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.22
            panel.animator().alphaValue = 0
        }, completionHandler: {
            Task { @MainActor in
                panel.orderOut(nil)
            }
        })
    }

    private func positionTopCenter(_ panel: NSPanel) {
        let screen = NSScreen.main ?? NSScreen.screens.first
        guard let visible = screen?.visibleFrame else { return }
        let width = panel.frame.width
        let height = panel.frame.height
        let x = visible.midX - width / 2
        let y = visible.maxY - height - 24
        panel.setFrameOrigin(NSPoint(x: x, y: y))
    }
}

struct MicroBreakHUDView: View {
    @ObservedObject var manager: FocusTimerManager

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .stroke(Color.primary.opacity(0.12), lineWidth: 3.5)
                Circle()
                    .trim(from: 0, to: manager.progress)
                    .stroke(
                        AppPhase.microBreak.accentColor,
                        style: StrokeStyle(lineWidth: 3.5, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .animation(.linear(duration: 0.2), value: manager.progress)

                Text("\(max(0, Int(ceil(manager.microBreakRemaining))))")
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .monospacedDigit()
            }
            .frame(width: 42, height: 42)

            VStack(alignment: .leading, spacing: 3) {
                Text("闭上眼睛，放空休息")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.primary)
                Text("听到提示音后继续专注")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 4)

            Button {
                manager.skipMicroBreak()
            } label: {
                Text("跳过")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(Color.primary.opacity(0.07), in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(width: 316, height: 76)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.primary.opacity(0.10), lineWidth: 0.8)
        )
        .padding(4)
    }
}
