import Flutter
import UIKit
import Vision

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let vision = DispatchQueue(label: "studio.guitarai.hands")

  override func application(_ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
    super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "GuitarHands") else { return }
    FlutterMethodChannel(name: "guitar/hands", binaryMessenger: registrar.messenger())
      .setMethodCallHandler { [weak self] call, result in
        if call.method == "release" { result(nil); return }
        guard call.method == "detect", let input = call.arguments as? [String:Any],
              let w=input["width"] as? Int, let h=input["height"] as? Int,
              let stride=input["row"] as? Int, let raw=input["y"] as? FlutterStandardTypedData,
              raw.data.count >= stride*h else { result(FlutterMethodNotImplemented); return }
        self?.vision.async {
          autoreleasepool {
            do {
              // camera_avfoundation mirrors and rotates the video data output with its preview.
              let image = CIImage(bitmapData:raw.data,bytesPerRow:stride,
                size:CGSize(width:w,height:h),format:.BGRA8,colorSpace:CGColorSpaceCreateDeviceRGB())
              let req = VNDetectHumanHandPoseRequest()
              req.maximumHandCount = 2
              try VNImageRequestHandler(ciImage:image,options:[:]).perform([req])
              let order:[VNHumanHandPoseObservation.JointName] = [
                .wrist,.thumbCMC,.thumbMP,.thumbIP,.thumbTip,
                .indexMCP,.indexPIP,.indexDIP,.indexTip,
                .middleMCP,.middlePIP,.middleDIP,.middleTip,
                .ringMCP,.ringPIP,.ringDIP,.ringTip,
                .littleMCP,.littlePIP,.littleDIP,.littleTip]
              var hands = [[String:Any]]()
              for hand in req.results ?? [] {
                let pts = try hand.recognizedPoints(.all)
                let valid = order.compactMap { pts[$0] }.filter { $0.confidence >= 0.3 }
                if valid.count == 21 {
                  let xy = valid.flatMap { [Double($0.location.x),1-Double($0.location.y)] }
                  hands.append(["side":"", "score":0.0, "points":xy])
                }
              }
              var grid = Data(count:4096)
              for i in 0..<4096 {
                grid[i]=raw.data[((i / 64)*h/64)*stride+((i%64)*w/64)*4+1]
              }
              let answer:[String:Any] = ["grid":FlutterStandardTypedData(bytes:grid),"hands":hands]
              DispatchQueue.main.async { result(answer) }
            } catch {
              DispatchQueue.main.async { result(FlutterError(code:"vision", message:"Vision",details:nil)) }
            }
          }
        }
      }
  }
}
