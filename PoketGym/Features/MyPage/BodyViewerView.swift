import SceneKit
import SwiftUI

/// One pose of the muscleman: always a picture, and a 3D model when one exists for it.
struct BodyPose: Identifiable, Hashable {
    let id: String
    let name: String
    /// File name (without extension) of the bundled USDZ model, if the pose has one.
    var model: String? = nil

    var imageName: String { "Brand/mm_\(id)" }

    static let all: [BodyPose] = [
        .init(id: "apose", name: "차렷", model: "muscleman_apose"),
        .init(id: "sidechest", name: "사이드 체스트"),
        .init(id: "lats", name: "백 랫 스프레드"),
        .init(id: "crab", name: "모스트 머스큘러"),
        .init(id: "overhead", name: "오버헤드 프레스"),
        .init(id: "squat", name: "스쿼트"),
        .init(id: "victory", name: "승리 포즈"),
    ]
}

/// SceneKit view of a bundled model. One finger turns it all the way around, two fingers zoom;
/// it turns slowly by itself until touched.
struct ModelSceneView: UIViewRepresentable {
    let modelName: String

    func makeUIView(context: Context) -> SCNView {
        let view = SCNView()
        view.backgroundColor = .clear
        view.antialiasingMode = .multisampling4X
        view.allowsCameraControl = true
        view.autoenablesDefaultLighting = false
        view.scene = Self.scene(named: modelName)
        view.pointOfView = view.scene?.rootNode.childNode(withName: "camera", recursively: false)
        view.defaultCameraController.interactionMode = .orbitTurntable
        view.defaultCameraController.inertiaEnabled = true
        view.defaultCameraController.target = SCNVector3(0, 0.5, 0)
        context.coordinator.startSpin(view)
        return view
    }

    func updateUIView(_ view: SCNView, context: Context) {
        if context.coordinator.current != modelName {
            context.coordinator.current = modelName
            view.scene = Self.scene(named: modelName)
            view.pointOfView = view.scene?.rootNode.childNode(withName: "camera", recursively: false)
            context.coordinator.startSpin(view)
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(current: modelName) }

    final class Coordinator {
        var current: String
        init(current: String) { self.current = current }

        func startSpin(_ view: SCNView) {
            guard !UIAccessibility.isReduceMotionEnabled, let body = view.scene?.rootNode.childNode(withName: "body", recursively: false) else { return }
            body.runAction(.repeatForever(.rotateBy(x: 0, y: .pi * 2, z: 0, duration: 14)), forKey: "spin")
        }
    }


    /// Reads the bundled `.pgmesh` file: "PGM1", vertex and face counts, then float32 positions,
    /// normals and texture coordinates, then uint32 triangle indices.
    static func loadGeometry(named name: String) -> SCNGeometry? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "pgmesh"),
              let data = try? Data(contentsOf: url, options: .mappedIfSafe), data.count > 12,
              data.prefix(4) == Data("PGM1".utf8) else { return nil }
        let v = Int(data.subdata(in: 4..<8).withUnsafeBytes { $0.loadUnaligned(as: UInt32.self) })
        let f = Int(data.subdata(in: 8..<12).withUnsafeBytes { $0.loadUnaligned(as: UInt32.self) })
        let posEnd = 12 + v * 12, nrmEnd = posEnd + v * 12, uvEnd = nrmEnd + v * 8, idxEnd = uvEnd + f * 12
        guard data.count >= idxEnd else { return nil }
        let positions = SCNGeometrySource(data: data.subdata(in: 12..<posEnd), semantic: .vertex, vectorCount: v,
                                          usesFloatComponents: true, componentsPerVector: 3, bytesPerComponent: 4, dataOffset: 0, dataStride: 12)
        let normals = SCNGeometrySource(data: data.subdata(in: posEnd..<nrmEnd), semantic: .normal, vectorCount: v,
                                        usesFloatComponents: true, componentsPerVector: 3, bytesPerComponent: 4, dataOffset: 0, dataStride: 12)
        let uvs = SCNGeometrySource(data: data.subdata(in: nrmEnd..<uvEnd), semantic: .texcoord, vectorCount: v,
                                    usesFloatComponents: true, componentsPerVector: 2, bytesPerComponent: 4, dataOffset: 0, dataStride: 8)
        let element = SCNGeometryElement(data: data.subdata(in: uvEnd..<idxEnd), primitiveType: .triangles, primitiveCount: f,
                                         bytesPerIndex: 4)
        let geometry = SCNGeometry(sources: [positions, normals, uvs], elements: [element])
        let material = SCNMaterial()
        material.lightingModel = .blinn
        if let path = Bundle.main.path(forResource: name + "_tex", ofType: "jpg") { material.diffuse.contents = UIImage(contentsOfFile: path) }
        else { material.diffuse.contents = UIColor(white: 0.62, alpha: 1) }
        material.specular.contents = UIColor(white: 0.25, alpha: 1)
        material.shininess = 0.35
        geometry.materials = [material]
        return geometry
    }

    /// The model, centered, with a soft three-light rig and a camera framed on the whole body.
    static func scene(named name: String) -> SCNScene {
        let scene = SCNScene()
        let holder = SCNNode()
        holder.name = "body"
        if let geometry = loadGeometry(named: name) {
            let node = SCNNode(geometry: geometry)
            // The mesh faces sideways in its file; turn it so the pose starts facing the camera.
            node.eulerAngles.y = -.pi / 2
            holder.addChildNode(node)
        }
        scene.rootNode.addChildNode(holder)

        let camera = SCNNode()
        camera.name = "camera"
        camera.camera = SCNCamera()
        camera.camera?.fieldOfView = 34
        camera.camera?.zNear = 0.05
        camera.position = SCNVector3(0, 0.52, 2.5)
        scene.rootNode.addChildNode(camera)

        func light(_ type: SCNLight.LightType, _ intensity: CGFloat, _ position: SCNVector3) -> SCNNode {
            let node = SCNNode()
            node.light = SCNLight()
            node.light?.type = type
            node.light?.intensity = intensity
            node.position = position
            node.look(at: SCNVector3(0, 0.5, 0))
            return node
        }
        scene.rootNode.addChildNode(light(.ambient, 450, SCNVector3(0, 1, 2)))
        scene.rootNode.addChildNode(light(.directional, 900, SCNVector3(1.5, 2, 2.5)))
        scene.rootNode.addChildNode(light(.directional, 500, SCNVector3(-2, 1, -1.5)))
        return scene
    }
}

/// The muscleman from every side: pick a pose; poses with a 3D model can be turned and zoomed.
struct BodyViewerView: View {
    @Environment(\.theme) private var theme
    @State private var pose = BodyPose.all[0]

    var body: some View {
        PGScreen {
            Text("내 근육맨").font(PGFont.question).padding(.top, 4)
            stage
            Text(pose.model != nil ? "손가락으로 돌려 보고, 두 손가락으로 크게 볼 수 있어요" : "이 포즈의 3D 모델은 아직 없어요")
                .font(PGFont.caption).muted()
                .frame(maxWidth: .infinity, alignment: .center)
            posePicker
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(theme.bg, for: .navigationBar)
        .toolbarColorScheme(theme.colorScheme, for: .navigationBar)
    }

    private var stage: some View {
        ZStack {
            if let model = pose.model {
                ModelSceneView(modelName: model)
                    .accessibilityLabel("\(pose.name) 3D 모델. 한 손가락으로 돌려 볼 수 있어요")
                    .accessibilityIdentifier("body.model3d")
            } else {
                Image(pose.imageName).resizable().scaledToFit().padding(8)
                    .accessibilityLabel("\(pose.name) 포즈")
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 420)
        .background(Color(red: 0.07, green: 0.07, blue: 0.08), in: RoundedRectangle(cornerRadius: PGMetric.cardRadius, style: .continuous))
        .overlay(alignment: .topTrailing) {
            if pose.model != nil {
                Label("3D", systemImage: "rotate.3d").font(.pg(size: 12, weight: .bold)).foregroundStyle(.white.opacity(0.8)).padding(12)
            }
        }
    }

    private var posePicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(BodyPose.all) { item in
                    Button { withAnimation(.snappy) { pose = item } } label: {
                        VStack(spacing: 6) {
                            Image(item.imageName).resizable().scaledToFill()
                                .frame(width: 66, height: 88, alignment: .top).clipped()
                                .background(Color.black)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(theme.text.opacity(item == pose ? 0.9 : 0.15), lineWidth: item == pose ? 2 : 1))
                            Text(item.name).font(.pg(size: 11, weight: .bold)).lineLimit(1).frame(width: 78)
                            if item.model != nil { Text("3D").font(.pg(size: 10, weight: .bold)).muted() }
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(item.model != nil ? "\(item.name), 3D" : item.name)
                    .accessibilityAddTraits(item == pose ? .isSelected : [])
                }
            }
        }
    }
}
