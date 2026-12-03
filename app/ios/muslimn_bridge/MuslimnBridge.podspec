# The Rust core (muslimn-bridge) as a framework. A script phase builds the static library with cargo for
# the SDK being built, and the framework links all of it in, so `muslimn_call` and `muslimn_free` are
# exported from `MuslimnBridge.framework`, which Dart opens by name. The framework is embedded and
# signed by Xcode like any other, which is what the App Store wants.
Pod::Spec.new do |s|
  s.name             = 'MuslimnBridge'
  s.version          = '0.1.0'
  s.summary          = 'Muslimn core: prayer times, qibla, calendar and Quran packs, over a C ABI.'
  s.description      = 'Builds crates muslimn-bridge with cargo and links it into one framework.'
  s.homepage         = 'https://github.com/feeefapp/muslimn'
  s.license          = { :type => 'MIT' }
  s.author           = { 'Muslimn' => 'muslimn@feeef.org' }
  s.source           = { :path => '.' }
  s.platform         = :ios, '15.0'
  s.source_files     = 'Classes/*.c'
  s.static_framework = false

  s.script_phase = {
    :name => 'Build Muslimn bridge',
    :script => 'sh "$PODS_TARGET_SRCROOT/build_bridge.sh"',
    :execution_position => :before_compile,
    :input_files => [],
    :output_files => ['$(PODS_TARGET_SRCROOT)/build/$(CONFIGURATION)-$(PLATFORM_NAME)/libmuslimn_bridge.a'],
  }

  s.pod_target_xcconfig = {
    'OTHER_LDFLAGS' => '-force_load "$(PODS_TARGET_SRCROOT)/build/$(CONFIGURATION)-$(PLATFORM_NAME)/libmuslimn_bridge.a"',
    'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'x86_64',
  }
end
