require_relative '../../spec_helper'

describe Oxidized::API::WebApp do
  include Rack::Test::Methods

  def app
    Oxidized::API::WebApp
  end

  before do
    @nodes = mock('Oxidized::Nodes')
    app.set(:nodes, @nodes)
  end

  describe '/node/fetch/' do
    it 'gets the latest configuration of a node' do
      @nodes.expects(:fetch).with('sw42', nil).returns('Configuration of sw42')

      get '/node/fetch/sw42'
      _(last_response.ok?).must_equal true
      _(last_response.body).must_equal 'Configuration of sw42'
    end

    it 'gets the configuration of a node when a group is given' do
      @nodes.expects(:fetch).with('sw42', 'mygroup').returns('Configuration of sw42')

      get '/node/fetch/mygroup/sw42'
      _(last_response.ok?).must_equal true
      _(last_response.body).must_equal 'Configuration of sw42'
    end

    it 'gets the configuration of a node when a group contains /' do
      @nodes.expects(:fetch).with('sw42', 'my/group').returns('Configuration of sw42')

      get '/node/fetch/my/group/sw42'
      _(last_response.ok?).must_equal true
      _(last_response.body).must_equal 'Configuration of sw42'
    end

    it 'returns 404 with an error message when the node is not found' do
      @nodes.expects(:fetch).with('sw12', nil).raises(Oxidized::NodeNotFound, 'unable to find \'sw12\'')

      get '/node/fetch/sw12'
      _(last_response.status).must_equal 404
      _(last_response.body).must_equal 'Node not found: sw12'
    end

    it 'returns 404 with a JSON error message when the node is not found' do
      @nodes.expects(:fetch).with('sw12', nil).raises(Oxidized::NodeNotFound, 'unable to find \'sw12\'')

      get '/node/fetch/sw12.json'
      _(last_response.status).must_equal 404
      _(last_response.content_type).must_match %r{^application/json}
      _(last_response.body).must_equal '["Node not found: sw12"]'
    end

    it 'converts a non-UTF-8 configuration to UTF-8 in JSON' do
      configuration = "hostname r\xE9seau\ndescription Liaison vers le b\xE2timent principal \xE0 l'\xE9tage\n".b
      @nodes.expects(:fetch).with('sw42', nil).returns(configuration)

      get '/node/fetch/sw42.json'
      _(last_response.ok?).must_equal true
      _(JSON.parse(last_response.body)).must_equal(
        ["hostname réseau\n", "description Liaison vers le bâtiment principal à l'étage\n"]
      )
    end

    it 'returns a message instead of binary data in JSON' do
      @nodes.expects(:fetch).with('sw42', nil).returns("\x00\x01\x02\xFF\xFE\x00".b)

      get '/node/fetch/sw42.json'
      _(last_response.ok?).must_equal true
      _(JSON.parse(last_response.body)).must_equal ['The text contains binary values - cannot display']
    end
  end

  describe '/node/show/' do
    it 'returns 404 with an error message when the node is not found' do
      @nodes.expects(:show).with('sw12').raises(Oxidized::NodeNotFound, 'unable to find \'sw12\'')

      get '/node/show/sw12'
      _(last_response.status).must_equal 404
      _(last_response.content_type).must_match %r{^text/html}
      _(last_response.body).must_include '<div class="alert alert-warning">Node not found: sw12</div>'
    end

    it 'returns 404 with a JSON error message when the node is not found' do
      @nodes.expects(:show).with('sw12').raises(Oxidized::NodeNotFound, 'unable to find \'sw12\'')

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
      @nodes.expects(:next).with('sw42')
      get '/node/next/sw42'

      _(last_response.redirect?).must_equal true
      _(last_response.location).must_equal 'http://example.org/nodes'
    end

    it 'returns 404 with an error message when the node is not found' do
      @nodes.expects(:next).with('sw12').raises(Oxidized::NodeNotFound, 'unable to find \'sw12\'')

      get '/node/next/sw12'
      _(last_response.status).must_equal 404
      _(last_response.body).must_include '<div class="alert alert-warning">Node not found: sw12</div>'
    end

    it 'returns 404 with a JSON error message when the node is not found with put' do
      data = { 'user' => 'me' }
      @nodes.expects(:next).with('sw12', data).raises(Oxidized::NodeNotFound, 'unable to find \'sw12\'')

      put '/node/next/sw12.json', data.to_json, "CONTENT_TYPE" => "application/json"
      _(last_response.status).must_equal 404
      _(last_response.content_type).must_match %r{^application/json}
      _(last_response.body).must_equal '["Node not found: sw12"]'
    end

    it 'returns ok when requiring json' do
      @nodes.expects(:next).with('sw42')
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
      @nodes.expects(:next).with('sw42', data)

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
      @nodes.expects(:next).with('sw42', data)

      put '/node/next/mygroup/sw42', data.to_json, "CONTENT_TYPE" => "application/json"

      _(last_response.redirect?).must_equal true
      _(last_response.location).must_equal 'http://example.org/nodes'
    end

    it 'accepts a JSON body without the content type application/json' do
      data = { 'user' => 'me', 'msg' => 'a & b = c' }
      @nodes.expects(:next).with('sw42', data)

      # default content type of curl -d
      put '/node/next/sw42.json', data.to_json, 'CONTENT_TYPE' => 'application/x-www-form-urlencoded'

      _(last_response.ok?).must_equal true
      _(last_response.body).must_equal '["ok"]'
    end

    it 'passes no options with an empty body' do
      @nodes.expects(:next).with('sw42', {})

      put '/node/next/sw42.json', '', 'CONTENT_TYPE' => 'application/json'

      _(last_response.ok?).must_equal true
    end

    ['{"user":', '[1]', '1', 'null', '"text"'].each do |body|
      it "returns 400 with the invalid JSON body #{body}" do
        @nodes.expects(:next).never

        put '/node/next/sw42.json', body, 'CONTENT_TYPE' => 'application/json'

        _(last_response.status).must_equal 400
        _(last_response.body).must_equal '["Invalid JSON body"]'
      end
    end
  end
end
