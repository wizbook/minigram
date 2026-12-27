# One-time: the App Store Connect app record (the API key cannot create apps). Reuses the spaceauth session.
require 'spaceship'
NAME = ARGV[0] || 'Undergram'
u = 'palexlfg@gmail.com'
t = Spaceship::TunesClient.new; t.user = u; t.send(:load_session_from_file); t.send(:fetch_olympus_session)
p = Spaceship::PortalClient.new; p.user = u; p.send(:load_session_from_file); p.send(:fetch_olympus_session); p.team_id = 'L684KXDTQZ'
Spaceship::ConnectAPI.client = Spaceship::ConnectAPI::Client.new(tunes_client: t, portal_client: p)
app = Spaceship::ConnectAPI::App.find('ai.wizbook.undergram')
unless app
  Spaceship::ConnectAPI::App.create(name: NAME, version_string: '1.0', sku: 'undergram', primary_locale: 'en-US',
                                    bundle_id: 'ai.wizbook.undergram', platforms: ['IOS'])
  app = Spaceship::ConnectAPI::App.find('ai.wizbook.undergram')
end
puts "app #{app.id} #{app.name}"
