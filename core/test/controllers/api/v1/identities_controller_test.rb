require "test_helper"

class Api::V1::IdentitiesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @identity = Identity.create!(email: "me@#{SecureRandom.hex}.com", staff: true)
    @personal = Account.create_with_owner(account: { name: "Me", slug: "me-#{rand(1000..9999)}", personal: true }, owner: { name: "Me", identity: @identity })
    @team = Account.create_with_owner(account: { name: "Team", slug: "team-#{rand(1000..9999)}" }, owner: { name: "Me", identity: @identity })
  end

  test "returns the identity with its accounts" do
    sign_in_with_cookie(@identity)

    get api_v1_identity_url
    assert_response :success

    json = JSON.parse(response.body)
    assert_equal @identity.id, json["id"]
    assert_equal @identity.email, json["email"]
    assert_equal true, json["staff"]
    assert_equal [ @personal.slug, @team.slug ].sort, json["accounts"].map { it["slug"] }.sort
    assert_equal "owner", json["accounts"].first.dig("user", "role")
    assert_match %r{\Ahttps://secure\.gravatar\.com/avatar/[0-9a-f]{32}\?s=80&d=404\z}, json["accounts"].first.dig("user", "avatar_url")
  end

  test "accepts a bearer token" do
    session = @identity.sessions.create!

    get api_v1_identity_url, headers: { "Authorization" => "Bearer #{session.signed_id}" }
    assert_response :success
  end

  test "returns 401 JSON when unauthenticated" do
    get api_v1_identity_url
    assert_response :unauthorized
    assert_equal "Unauthorized", JSON.parse(response.body)["error"]
  end

  test "account-scoped endpoints accept the session cookie" do
    sign_in_with_cookie(@identity)

    get "/api/v1/accounts/#{@team.slug}/stats"
    assert_response :success
  end

  test "account-scoped endpoints reject accounts the identity doesn't belong to" do
    other = Account.create!(name: "Other", slug: "other-#{rand(1000..9999)}")
    sign_in_with_cookie(@identity)

    get "/api/v1/accounts/#{other.slug}/stats"
    assert_response :forbidden
  end

  test "account-scoped endpoints reject inactive members" do
    @identity.users.find_by!(account: @team).update!(active: false)
    sign_in_with_cookie(@identity)

    get "/api/v1/accounts/#{@team.slug}/stats"
    assert_response :forbidden
  end
end
