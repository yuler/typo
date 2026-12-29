json.partial! "api/v1/identities/identity", identity: @identity
json.name @identity.display_name

json.accounts @identity.users.active.includes(:account).order(:created_at) do |user|
  json.partial! "api/v1/accounts/account", account: user.account
  json.user do
    json.extract! user, :id, :name, :role
    json.avatar_url user.avatar_url
  end
end
