Pod::Spec.new do |s|
  s.name = 'velin_native'
  s.version = '0.1.0'
  s.summary = 'Private native camera and document image engine for Velin.'
  s.description = s.summary
  s.homepage = 'https://github.com/mttbrbr/velin'
  s.license = { :type => 'Private' }
  s.author = 'Velin contributors'
  s.source = { :path => '.' }
  s.source_files = 'Classes/**/*.{h,m,mm,swift}'
  s.public_header_files = 'Classes/VLImageEngine.h'
  s.vendored_frameworks = 'Frameworks/opencv2.xcframework'
  s.dependency 'Flutter'
  s.platform = :ios, '17.0'
  s.swift_version = '5.9'
  s.frameworks = 'AVFoundation', 'CoreVideo', 'CoreGraphics', 'ImageIO', 'UniformTypeIdentifiers'
  s.libraries = 'c++'
  s.pod_target_xcconfig = {
    'DEFINES_MODULE' => 'YES',
    'CLANG_CXX_LANGUAGE_STANDARD' => 'c++17',
    'HEADER_SEARCH_PATHS' => '$(inherited) "${PODS_TARGET_SRCROOT}/../native/include"'
  }
  s.resource_bundles = { 'velin_native_privacy' => ['Resources/PrivacyInfo.xcprivacy'] }
end
