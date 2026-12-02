# The Rust core (deen-bridge) as a framework. A script phase builds the static library with cargo for
# the SDK being built, and the framework links all of it in, so `deen_call` and `deen_free` are
# exported from `DeenBridge.framework`, which Dart opens by name. The framework is embedded and
# signed by Xcode like any other, which is what the App Store wants.
Pod::Spec.new do |s|
  s.name             = 'DeenBridge'
  s.version          = '0.1.0'
  s.summary          = 'Deen core: prayer times, qibla, calendar and Quran packs, over a C ABI.'
  s.description      = 'Builds crates deen-bridge with cargo and links it into one framework.'
  s.homepage         = 'https://github.com/feeefapp/muslimn'
  s.license          = { :type => 'MIT' }
  s.author           = { 'Deen' => 'deen@feeef.org' }
  s.source           = { :path => '.' }
  s.platform         = :ios, '15.0'
  s.source_files     = 'Classes/*.c'
  s.static_framework = false

  s.script_phase = {
    :name => 'Build Deen bridge',
    :script => 'sh "$PODS_TARGET_SRCROOT/build_bridge.sh"',
    :execution_position => :before_compile,
    :input_files => [],
    :output_files => ['$(PODS_TARGET_SRCROOT)/build/$(CONFIGURATION)-$(PLATFORM_NAME)/libdeen_bridge.a'],
  }

  s.pod_target_xcconfig = {
    'OTHER_LDFLAGS' => '-force_load "$(PODS_TARGET_SRCROOT)/build/$(CONFIGURATION)-$(PLATFORM_NAME)/libdeen_bridge.a"',
    'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'x86_64',
  }
end
