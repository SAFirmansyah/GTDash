import Foundation
import MLXLMCommon

public struct MyQwen3Model {
    // Dynamically find the folder inside the iOS app bundle
    static func getLocalModelURL() -> URL {
        // "MyQwenModel" MUST match the exact name of the folder you dragged into Xcode
        guard let url = Bundle.main.url(forResource: "mlx_model", withExtension: nil) else {
            fatalError("Could not find the model folder in the app bundle.")
        }
        return url
    }
    
    // Create the configuration using the bundle directory
    static let qwen3Finetuned = ModelConfiguration(
        directory: getLocalModelURL()
    )
}