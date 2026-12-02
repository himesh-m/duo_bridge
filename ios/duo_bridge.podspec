Pod::Spec.new do |s|
  s.name             = 'duo_bridge'
  s.version          = '0.1.0'
  s.summary          = 'iPhone Duo fold and hinge bridge for Flutter (local package).'
  s.description      = 'Reads UIView.reservedRegions and UIHingeInteraction and streams them to Dart.'
  s.homepage         = 'https://example.invalid/duo_bridge'
  s.license          = { :type => 'Proprietary' }
  s.author           = { 'Mobile team' => 'mobile@example.invalid' }
  s.source           = { :path => '.' }
  s.source_files     = 'Classes/**/*'
  s.dependency 'Flutter'
  s.platform         = :ios, '15.0'
  s.swift_version    = '5.0'
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES' }
end
