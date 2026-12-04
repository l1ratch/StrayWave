import SwiftUI
import AVKit

/// Нативная кнопка выбора аудиовыхода (AirPlay 2).
struct AirPlayRoutePicker: UIViewRepresentable {
    var prioritizesVideoDevices: Bool = false
    var tintColor: UIColor = .label

    func makeUIView(context: Context) -> AVRoutePickerView {
        let picker = AVRoutePickerView()
        picker.prioritizesVideoDevices = prioritizesVideoDevices
        picker.tintColor = tintColor
        picker.activeTintColor = tintColor
        return picker
    }

    func updateUIView(_ uiView: AVRoutePickerView, context: Context) {
        uiView.prioritizesVideoDevices = prioritizesVideoDevices
        uiView.tintColor = tintColor
        uiView.activeTintColor = tintColor
    }
}
