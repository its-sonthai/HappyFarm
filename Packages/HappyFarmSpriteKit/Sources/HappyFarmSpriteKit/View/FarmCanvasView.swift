import SpriteKit
import SwiftUI

#if canImport(UIKit)
import UIKit

public struct FarmCanvasView: UIViewRepresentable {
    public let scene: FarmScene
    public let activeTool: FarmInteractionTool

    public init(scene: FarmScene, activeTool: FarmInteractionTool) {
        self.scene = scene
        self.activeTool = activeTool
    }

    public func makeCoordinator() -> Coordinator {
        Coordinator(scene: scene)
    }

    public func makeUIView(context: Context) -> SKView {
        let skView = SKView()
        skView.ignoresSiblingOrder = true
        skView.shouldCullNonVisibleNodes = true
        skView.preferredFramesPerSecond = 60
        skView.allowsTransparency = false
        skView.isMultipleTouchEnabled = true
        skView.presentScene(scene)

        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTap(_:)))
        let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handlePan(_:)))
        pan.maximumNumberOfTouches = 1
        let pinch = UIPinchGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handlePinch(_:)))

        tap.delegate = context.coordinator
        pan.delegate = context.coordinator
        pinch.delegate = context.coordinator

        skView.addGestureRecognizer(tap)
        skView.addGestureRecognizer(pan)
        skView.addGestureRecognizer(pinch)

        return skView
    }

    public func updateUIView(_ uiView: SKView, context: Context) {
        if scene.activeTool != activeTool {
            scene.activeTool = activeTool
        }
        context.coordinator.scene = scene
    }

    @MainActor
    public final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        public var scene: FarmScene
        private var isSweepingPlots = false
        private var lastPanPoint: CGPoint = .zero

        public init(scene: FarmScene) {
            self.scene = scene
        }

        @objc public func handleTap(_ recognizer: UITapGestureRecognizer) {
            guard recognizer.state == .ended, let view = recognizer.view else { return }
            let viewPoint = recognizer.location(in: view)
            let scenePoint = scene.convertPoint(fromView: viewPoint)
            scene.handleTap(atScenePoint: scenePoint)
        }

        @objc public func handlePan(_ recognizer: UIPanGestureRecognizer) {
            guard let view = recognizer.view else { return }
            let viewPoint = recognizer.location(in: view)
            let scenePoint = scene.convertPoint(fromView: viewPoint)

            switch recognizer.state {
            case .began:
                lastPanPoint = viewPoint
                scene.resetSweepSession()
                if scene.activeTool.supportsSweepGesture && scene.plotId(atScenePoint: scenePoint) != nil {
                    isSweepingPlots = true
                    scene.handleSweep(atScenePoint: scenePoint)
                } else {
                    isSweepingPlots = false
                }

            case .changed:
                if isSweepingPlots {
                    scene.handleSweep(atScenePoint: scenePoint)
                } else {
                    let delta = CGPoint(x: viewPoint.x - lastPanPoint.x, y: viewPoint.y - lastPanPoint.y)
                    scene.panCamera(byViewDelta: delta)
                    lastPanPoint = viewPoint
                }

            case .ended, .cancelled, .failed:
                isSweepingPlots = false
                scene.resetSweepSession()

            default:
                break
            }
        }

        @objc public func handlePinch(_ recognizer: UIPinchGestureRecognizer) {
            guard recognizer.state == .changed else { return }
            scene.zoomCamera(byPinchScale: recognizer.scale)
            recognizer.scale = 1.0
        }

        public func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            false
        }
    }
}
#else
public struct FarmCanvasView: View {
    public let scene: FarmScene
    public let activeTool: FarmInteractionTool

    public init(scene: FarmScene, activeTool: FarmInteractionTool) {
        self.scene = scene
        self.activeTool = activeTool
    }

    public var body: some View {
        SpriteView(scene: scene)
            .onAppear {
                scene.activeTool = activeTool
            }
            .onChange(of: activeTool) { _, next in
                scene.activeTool = next
            }
    }
}
#endif
