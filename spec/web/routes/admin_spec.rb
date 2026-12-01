require_relative '../../spec_helper'

describe Oxidized::API::WebApp do
  include Rack::Test::Methods

  def app
    Oxidized::API::WebApp
  end

  describe '/admin' do
    it 'renders the reload button with the reload url' do
      get '/admin', {}, 'SCRIPT_NAME' => '/oxidized'

      _(last_response.ok?).must_equal true
      _(last_response.body).must_include 'id="reload"'
      _(last_response.body).must_include 'data-url="/oxidized/reload.json"'
    end
  end

  describe '/reload' do
    before do
      @nodes = mock('Oxidized::Nodes')
      app.set(:nodes, @nodes)
    end

    it 'reloads the list of nodes' do
      @nodes.expects(:load).with

      get '/reload.json'

      _(last_response.ok?).must_equal true
      _(JSON.parse(last_response.body)).must_equal ['reloaded list of nodes']
    end
  end
end
