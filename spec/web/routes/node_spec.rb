require_relative '../../spec_helper'

describe Oxidized::API::WebApp do
  include Rack::Test::Methods

  def app
    Oxidized::API::WebApp
  end

  before do
    @api = mock('Oxidized::Extensions::API').responds_like(Oxidized::Extensions::API)
    app.set(:api, @api)
    app.set(:configuration, { hide_node_vars: [], mtime_from_versions: false })
  end

  describe '/node/fetch/' do
    it 'gets the latest configuration of a node' do
      @api.expects(:stored_config).with('sw42', group: nil).returns('Configuration of sw42')

      get '/node/fetch/sw42'
      _(last_response.ok?).must_equal true
      _(last_response.body).must_equal 'Configuration of sw42'
    end

    it 'gets the configuration of a node when a group is given' do
      @api.expects(:stored_config).with('sw42', group: 'mygroup').returns('Configuration of sw42')

      get '/node/fetch/mygroup/sw42'
      _(last_response.ok?).must_equal true
      _(last_response.body).must_equal 'Configuration of sw42'
    end

    it 'gets the configuration of a node when a group contains /' do
      @api.expects(:stored_config).with('sw42', group: 'my/group').returns('Configuration of sw42')

      get '/node/fetch/my/group/sw42'
      _(last_response.ok?).must_equal true
      _(last_response.body).must_equal 'Configuration of sw42'
    end

    it 'returns 404 with an error message when the node is not found' do
      @api.expects(:stored_config).with('sw12', group: nil).raises(Oxidized::NodeNotFound, 'unable to find \'sw12\'')
      @api.expects(:stored_config).with('sw12', group: :any).raises(Oxidized::NodeNotFound, 'unable to find \'sw12\'')

      get '/node/fetch/sw12'
      _(last_response.status).must_equal 404
      _(last_response.body).must_equal 'Node not found: sw12'
    end

    it 'returns 404 with a JSON error message when the node is not found' do
      @api.expects(:stored_config).with('sw12', group: nil).raises(Oxidized::NodeNotFound, 'unable to find \'sw12\'')
      @api.expects(:stored_config).with('sw12', group: :any).raises(Oxidized::NodeNotFound, 'unable to find \'sw12\'')

      get '/node/fetch/sw12.json'
      _(last_response.status).must_equal 404
      _(last_response.content_type).must_match %r{^application/json}
      _(last_response.body).must_equal '["Node not found: sw12"]'
    end

    it 'converts a non-UTF-8 configuration to UTF-8 in JSON' do
      configuration = "hostname r\xE9seau\ndescription Liaison vers le b\xE2timent principal \xE0 l'\xE9tage\n".b
      @api.expects(:stored_config).with('sw42', group: nil).returns(configuration)

      get '/node/fetch/sw42.json'
      _(last_response.ok?).must_equal true
      _(JSON.parse(last_response.body)).must_equal(
        ["hostname réseau\n", "description Liaison vers le bâtiment principal à l'étage\n"]
      )
    end

    it 'gets the configuration of the node in any group when there is no node without group' do
      @api.expects(:stored_config).with('sw42', group: nil).raises(Oxidized::NodeNotFound, 'no node without group')
      @api.expects(:stored_config).with('sw42', group: :any).returns('Configuration of site1/sw42')

      get '/node/fetch/sw42'
      _(last_response.ok?).must_equal true
      _(last_response.body).must_equal 'Configuration of site1/sw42'
    end

    it 'prefers the node without group over a node with the same name in a group' do
      @api.expects(:stored_config).with('sw42', group: nil).returns('Configuration of sw42')
      @api.expects(:stored_config).with('sw42', group: :any).never

      get '/node/fetch/sw42'
      _(last_response.body).must_equal 'Configuration of sw42'
    end

    it 'returns 404 when no configuration is stored for the node' do
      @api.expects(:stored_config).with('sw42', group: nil).raises(Oxidized::ConfigNotFound, 'no configuration')

      get '/node/fetch/sw42.json'
      _(last_response.status).must_equal 404
      _(JSON.parse(last_response.body)).must_equal ['No configuration stored for sw42']
    end

    it 'returns 400 when the node exists in several groups and no group is given' do
      @api.expects(:stored_config).with('sw42', group: nil).raises(Oxidized::NodeNotFound, 'no node without group')
      @api.expects(:stored_config).with('sw42', group: :any)
          .raises(Oxidized::AmbiguousNode, "'sw42' exists in several groups (\"a\", \"b\"), specify the group")

      get '/node/fetch/sw42.json'
      _(last_response.status).must_equal 400
      _(JSON.parse(last_response.body)).must_equal ["'sw42' exists in several groups (\"a\", \"b\"), specify the group"]
    end

    it 'returns 501 when the output does not support fetch' do
      @api.expects(:stored_config).with('sw42', group: nil)
          .raises(Oxidized::NotSupported, 'output Oxidized::Output::Http does not support fetch')

      get '/node/fetch/sw42.json'
      _(last_response.status).must_equal 501
      _(JSON.parse(last_response.body)).must_equal ['output Oxidized::Output::Http does not support fetch']
    end

    it 'returns 400 as text when the node exists in several groups' do
      @api.expects(:stored_config).with('sw42', group: nil).raises(Oxidized::NodeNotFound, 'no node without group')
      @api.expects(:stored_config).with('sw42', group: :any).raises(Oxidized::AmbiguousNode, 'specify the group')

      get '/node/fetch/sw42'
      _(last_response.status).must_equal 400
      _(last_response.content_type).must_match %r{^text/plain}
      _(last_response.body).must_equal 'specify the group'
    end

    it 'returns 501 as text when the output does not support fetch' do
      @api.expects(:stored_config).with('sw42', group: nil)
          .raises(Oxidized::NotSupported, 'output Oxidized::Output::Http does not support fetch')

      get '/node/fetch/sw42'
      _(last_response.status).must_equal 501
      _(last_response.content_type).must_match %r{^text/plain}
      _(last_response.body).must_equal 'output Oxidized::Output::Http does not support fetch'
    end

    it 'returns a message instead of binary data in JSON' do
      @api.expects(:stored_config).with('sw42', group: nil).returns("\x00\x01\x02\xFF\xFE\x00".b)

      get '/node/fetch/sw42.json'
      _(last_response.ok?).must_equal true
      _(JSON.parse(last_response.body)).must_equal ['The text contains binary values - cannot display']
    end
  end

  describe '/node/show/' do
    it 'shows a node of a group' do
      @api.expects(:node).with('sw42', group: 'my/group')
          .returns({ name: 'sw42', full_name: 'my/group/sw42', group: 'my/group', model: 'IOS', vars: {} })

      get '/node/show/my/group/sw42.json'
      _(last_response.ok?).must_equal true
      _(JSON.parse(last_response.body)['full_name']).must_equal 'my/group/sw42'
    end

    it 'returns 404 with an error message when the node is not found' do
      @api.expects(:node).with('sw12', group: nil).raises(Oxidized::NodeNotFound, 'unable to find \'sw12\'')
      @api.expects(:node).with('sw12', group: :any).raises(Oxidized::NodeNotFound, 'unable to find \'sw12\'')

      get '/node/show/sw12'
      _(last_response.status).must_equal 404
      _(last_response.content_type).must_match %r{^text/html}
      _(last_response.body).must_include '<div class="alert alert-warning">Node not found: sw12</div>'
    end

    it 'returns 404 with a JSON error message when the node is not found' do
      @api.expects(:node).with('sw12', group: nil).raises(Oxidized::NodeNotFound, 'unable to find \'sw12\'')
      @api.expects(:node).with('sw12', group: :any).raises(Oxidized::NodeNotFound, 'unable to find \'sw12\'')

      get '/node/show/sw12.json'
      _(last_response.status).must_equal 404
      _(last_response.content_type).must_match %r{^application/json}
      _(last_response.body).must_equal '["Node not found: sw12"]'
    end
  end

  describe '/node/next/' do
    it 'marks a node to be reloaded, then redirects to /nodes' do
      # Don't know why the method has been called Nodes#next...
      # This is for reloading the node configuration
      @api.expects(:trigger_backup).with('sw42', group: nil)
      get '/node/next/sw42'

      _(last_response.redirect?).must_equal true
      _(last_response.location).must_equal 'http://example.org/nodes'
    end

    it 'marks the node in every group when no node without group exists' do
      @api.expects(:trigger_backup).with('sw42', group: nil).raises(Oxidized::NodeNotFound, 'unable to find \'sw42\'')
      @api.expects(:trigger_backup).with('sw42', group: :any)
      get '/node/next/sw42.json'

      _(last_response.ok?).must_equal true
    end

    it 'marks the node in every group with put when no node without group exists' do
      @api.expects(:trigger_backup).with('sw42', group: nil, user: 'me')
          .raises(Oxidized::NodeNotFound, 'unable to find \'sw42\'')
      @api.expects(:trigger_backup).with('sw42', group: :any, user: 'me')

      put '/node/next/sw42.json', { 'user' => 'me' }.to_json, 'CONTENT_TYPE' => 'application/json'

      _(last_response.ok?).must_equal true
    end

    it 'marks a node of a group to be reloaded' do
      @api.expects(:trigger_backup).with('sw42', group: 'my/group')
      get '/node/next/my/group/sw42.json'

      _(last_response.ok?).must_equal true
    end

    it 'returns 404 with an error message when the node is not found' do
      @api.expects(:trigger_backup).with('sw12', group: nil).raises(Oxidized::NodeNotFound, 'unable to find \'sw12\'')
      @api.expects(:trigger_backup).with('sw12', group: :any).raises(Oxidized::NodeNotFound, 'unable to find \'sw12\'')

      get '/node/next/sw12'
      _(last_response.status).must_equal 404
      _(last_response.body).must_include '<div class="alert alert-warning">Node not found: sw12</div>'
    end

    it 'returns 404 with a JSON error message when the node is not found with put' do
      data = { 'user' => 'me' }
      @api.expects(:trigger_backup).with('sw12', group: nil, user: 'me')
          .raises(Oxidized::NodeNotFound, 'unable to find \'sw12\'')
      @api.expects(:trigger_backup).with('sw12', group: :any, user: 'me')
          .raises(Oxidized::NodeNotFound, 'unable to find \'sw12\'')

      put '/node/next/sw12.json', data.to_json, "CONTENT_TYPE" => "application/json"
      _(last_response.status).must_equal 404
      _(last_response.content_type).must_match %r{^application/json}
      _(last_response.body).must_equal '["Node not found: sw12"]'
    end

    it 'returns ok when requiring json' do
      @api.expects(:trigger_backup).with('sw42', group: nil)
      get '/node/next/sw42.json'

      _(last_response.ok?).must_equal true
      _(last_response.body).must_equal '["ok"]'
    end

    # Don't know if this feature is used by anyone...
    it 'attaches user/email/message to the commit when using put and json' do
      data = {
        'user' => 'me',
        'email' => 'me@example.com',
        'message' => 'minitest, rack/test & mock simply rock',
        'from' => 'unused variable!'
      }
      @api.expects(:trigger_backup).with('sw42', group: nil, user: 'me', email: 'me@example.com',
                                                 from: 'unused variable!')

      put '/node/next/sw42.json', data.to_json, "CONTENT_TYPE" => "application/json"

      _(last_response.ok?).must_equal true
      _(last_response.body).must_equal '["ok"]'
    end

    it 'attaches data to the commit when using a group and put, then redirects' do
      data = {
        'user' => 'me',
        'email' => 'me@example.com',
        'message' => 'minitest, rack/test & mock simply rock',
        'from' => 'unused variable!'
      }
      @api.expects(:trigger_backup).with('sw42', group: 'mygroup', user: 'me', email: 'me@example.com',
                                                 from: 'unused variable!')

      put '/node/next/mygroup/sw42', data.to_json, "CONTENT_TYPE" => "application/json"

      _(last_response.redirect?).must_equal true
      _(last_response.location).must_equal 'http://example.org/nodes'
    end

    it 'accepts a JSON body without the content type application/json' do
      data = { 'user' => 'me', 'msg' => 'a & b = c' }
      @api.expects(:trigger_backup).with('sw42', group: nil, user: 'me', msg: 'a & b = c')

      # default content type of curl -d
      put '/node/next/sw42.json', data.to_json, 'CONTENT_TYPE' => 'application/x-www-form-urlencoded'

      _(last_response.ok?).must_equal true
      _(last_response.body).must_equal '["ok"]'
    end

    it 'passes no options with an empty body' do
      @api.expects(:trigger_backup).with('sw42', group: nil)

      put '/node/next/sw42.json', '', 'CONTENT_TYPE' => 'application/json'

      _(last_response.ok?).must_equal true
    end

    ['{"user":', '[1]', '1', 'null', '"text"'].each do |body|
      it "returns 400 with the invalid JSON body #{body}" do
        @api.expects(:trigger_backup).never

        put '/node/next/sw42.json', body, 'CONTENT_TYPE' => 'application/json'

        _(last_response.status).must_equal 400
        _(last_response.body).must_equal '["Invalid JSON body"]'
      end
    end
  end
end
