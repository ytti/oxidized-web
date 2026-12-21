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
      @api = mock('Oxidized::Extensions::API').responds_like(Oxidized::Extensions::API)
      app.set(:api, @api)
    end

    it 'reloads the list of nodes' do
      Oxidized::API::WebApp.logger.expects(:warn).never
      @api.expects(:reload_source).with

      get '/reload.json'

      _(last_response.ok?).must_equal true
      _(JSON.parse(last_response.body)).must_equal ['reloaded list of nodes']
    end

    it 'reloads all nodes and logs a warning when a node is given' do
      Oxidized::API::WebApp.logger.expects(:warn).with(regexp_matches(/parameter node is ignored/))
      @api.expects(:reload_source).with

      get '/reload.json?node=sw5'

      _(last_response.ok?).must_equal true
      _(JSON.parse(last_response.body)).must_equal ['reloaded list of nodes']
    end
  end
end
