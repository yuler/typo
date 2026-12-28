json.array! @sessions do |session|
  json.extract! session, :id, :kind, :user_agent, :user_agent_summary, :desktop_version, :ip_address, :created_at, :last_active_at
  json.current session == Current.session
end
