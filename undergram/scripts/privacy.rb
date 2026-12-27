# App Privacy ("nutrition label") from fastlane/app_privacy_details.json, via the spaceauth session. Idempotent.
require 'spaceship'
u = 'palexlfg@gmail.com'
t = Spaceship::TunesClient.new; t.user = u; t.send(:load_session_from_file); t.send(:fetch_olympus_session)
p = Spaceship::PortalClient.new; p.user = u; p.send(:load_session_from_file); p.send(:fetch_olympus_session); p.team_id = 'L684KXDTQZ'
Spaceship::ConnectAPI.client = Spaceship::ConnectAPI::Client.new(tunes_client: t, portal_client: p)
app = Spaceship::ConnectAPI::App.find('ai.wizbook.undergram')
Spaceship::ConnectAPI::AppDataUsage.all(app_id: app.id).each(&:delete!)
JSON.parse(File.read(File.expand_path('~/capital/undergram/undergram/fastlane/app_privacy_details.json'))).each do |d|
  d['purposes'].each do |purpose|
    d['data_protections'].each do |prot|
      Spaceship::ConnectAPI::AppDataUsage.create(app_id: app.id, app_data_usage_category_id: d['category'],
        app_data_usage_protection_id: prot, app_data_usage_purpose_id: purpose)
    end
  end
end
Spaceship::ConnectAPI::AppDataUsagesPublishState.get(app_id: app.id).publish!
s = Spaceship::ConnectAPI::AppDataUsagesPublishState.get(app_id: app.id)
puts "privacy usages=#{Spaceship::ConnectAPI::AppDataUsage.all(app_id: app.id).size} published=#{s.published}"
