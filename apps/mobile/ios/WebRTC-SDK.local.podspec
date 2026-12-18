# The same WebRTC-SDK 150.7871.09 as CocoaPods trunk (the version flutter_webrtc 1.8.0 asks for), but taken from a copy
# already downloaded into ios/.webrtc/ (655 MB: on a slow network the normal download breaks before the end). The
# Podfile uses it only when that copy is there; other machines download it as usual.
Pod::Spec.new do |s|
  s.name = 'WebRTC-SDK'
  s.version = '150.7871.09'
  s.summary = 'WebRTC pre-compiled library for Darwin.'
  s.homepage = 'https://github.com/webrtc-sdk/Specs'
  s.license = { :type => 'BSD', :file => 'WebRTC.xcframework/LICENSE' }
  s.authors = 'webrtc-sdk'
  s.ios.deployment_target = '13.0'
  s.osx.deployment_target = '10.15'
  s.source = { :http => 'file://' + File.expand_path('.webrtc/WebRTC.xcframework.zip', __dir__) }
  s.vendored_frameworks = 'WebRTC.xcframework'
  s.pod_target_xcconfig = {
    'EXCLUDED_ARCHS[sdk=appletvsimulator*]' => 'x86_64',
    'EXCLUDED_ARCHS[sdk=xrsimulator*]' => 'x86_64',
  }
end
