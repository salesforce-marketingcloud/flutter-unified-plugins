require 'yaml'
pubspec = YAML.load_file(File.join(__dir__, '..', 'pubspec.yaml'))

Pod::Spec.new do |s|
  s.name             = pubspec['name']
  s.version          = pubspec['version']
  s.summary          = pubspec['description']
  s.description      = pubspec['description']
  s.homepage         = pubspec['homepage']
  s.license          = pubspec['license']
  s.author           = 'Salesforce Marketing Cloud'
  s.source           = { :path => '.' }
  s.source_files     = 'sfmc_inbox/Sources/**/*.swift'
  s.dependency 'Flutter'
  s.dependency 'MarketingCloud-SFMCSdk', '~> 5.0.0'
  s.dependency 'SFInboxFeatureSDK', '~> 1.0.0'
  s.platform         = :ios, '12.0'
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'ENABLE_BITCODE' => 'NO' }
  s.swift_version    = '5.0'

  s.test_spec 'Tests' do |test_spec|
    test_spec.source_files = 'Tests/**/*.{h,m,mm,swift}'
    test_spec.frameworks = 'XCTest'
    test_spec.requires_app_host = true
    test_spec.dependency 'MarketingCloud-AppGroupSDK'
  end
end
