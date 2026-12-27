# App Store Connect via the API key. Usage:
#   asc.rb next-build            -> prints max(build)+1 for Undergram
#   asc.rb upload <ipa>          -> altool upload, waits until the build is VALID
#   asc.rb submit <ver> <build>  -> new version, whatsNew, attach build, submit for review
require 'spaceship'
require 'shellwords'
KEY = JSON.parse(File.read(File.expand_path('~/.appstoreconnect/api_key.json')))
KID = KEY['key_id']; ISS = KEY['issuer_id']
Spaceship::ConnectAPI.token = Spaceship::ConnectAPI::Token.create(key_id: KID, issuer_id: ISS,
  filepath: File.expand_path("~/.appstoreconnect/private_keys/AuthKey_#{KID}.p8"))
BID = 'ai.wizbook.undergram'
# Build.all(version:) filters nothing server-side; match the build number client-side.
def build_numbered(app, bn)
  Spaceship::ConnectAPI::Build.all(app_id: app.id, sort: '-uploadedDate', limit: 50).find { |b| b.version == bn.to_s }
end
app = Spaceship::ConnectAPI::App.find(BID) or abort "no ASC app for #{BID} yet (create-app.rb)"

case ARGV[0]
when 'next-build'
  builds = Spaceship::ConnectAPI::Build.all(app_id: app.id, sort: '-uploadedDate', limit: 20)
  puts((builds.map { |b| b.version.to_i }.max || 0) + 1)
when 'upload'
  # the IPA's own build number: wait for THAT build, not whichever was uploaded last
  bn = `unzip -p #{ARGV[1].shellescape} 'Payload/*.app/Info.plist' | plutil -extract CFBundleVersion raw -o - -`.strip
  abort 'no CFBundleVersion in ipa' if bn.empty?
  ok = system('xcrun', 'altool', '--upload-app', '-f', ARGV[1], '-t', 'ios', '--apiKey', KID, '--apiIssuer', ISS)
  abort 'altool failed' unless ok
  120.times do
    b = build_numbered(app, bn)
    puts "build #{b&.version} #{b&.processing_state}"
    exit 0 if b&.processing_state == 'VALID'
    abort 'build invalid' if %w[INVALID FAILED].include?(b&.processing_state)
    sleep 10
  end
  abort 'processing timeout'
when 'submit'
  ver, bn = ARGV[1], ARGV[2]
  v = app.get_edit_app_store_version(platform: 'IOS') ||
      app.create_version(platform: 'IOS', version_string: ver)
  v.update(attributes: { version_string: ver }) if v.version_string != ver
  build = build_numbered(app, bn) or abort "no build #{bn}"
  v.select_build(build_id: build.id)
  loc = v.get_app_store_version_localizations.find { |l| l.locale == 'en-US' }
  loc&.update(attributes: { whats_new: "Follows Telegram #{ver}. Still no News tab." })
  sub = app.get_ready_review_submission(platform: 'IOS') || app.create_review_submission(platform: 'IOS')
  sub.add_app_store_version_to_review_items(app_store_version_id: v.id)
  sub.submit_for_review
  puts "submitted #{ver} (#{bn})"
else
  abort 'usage: asc.rb next-build | upload <ipa> | submit <ver> <build>'
end
