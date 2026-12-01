require_relative '../spec_helper'

describe 'internal server errors' do
  include Rack::Test::Methods

  # A separate app, as the middleware stack of WebApp is built on the first
  # request and raise_errors is on in the test environment
  def app
    @app ||= Class.new(Oxidized::API::WebApp) do
      set :environment, :development
      set :raise_errors, false
      set :host_authorization, { permitted_hosts: [] }

      get '/raise' do
        raise 'boom from /raise'
      end

      get '/raise.json' do
        @json = true
        raise 'boom from /raise.json'
      end
    end
  end

  before do
    @logger = mock('logger')
    Oxidized::API::WebApp.any_instance.stubs(:logger).returns(@logger)
  end

  it 'returns an error page without backtrace and logs the error' do
    @logger.expects(:error).with do |message, exception|
      message == 'GET /raise' && exception.is_a?(RuntimeError) && exception.message == 'boom from /raise'
    end

    get '/raise', {}, { 'HTTP_X_SECRET' => 'secret-header' }

    _(last_response.status).must_equal 500
    _(last_response.content_type).must_include 'text/html'
    _(last_response.body).must_include '<div class="alert alert-danger">Internal Server Error</div>'
    _(last_response.body).wont_include 'boom'
    _(last_response.body).wont_include 'secret-header'
    _(last_response.body).wont_include __FILE__
  end

  it 'returns JSON for JSON requests' do
    @logger.expects(:error)

    get '/raise.json'

    _(last_response.status).must_equal 500
    _(last_response.content_type).must_include 'application/json'
    _(JSON.parse(last_response.body)).must_equal ['Internal Server Error']
  end

  it 'falls back to plain text when the error page fails' do
    @logger.expects(:error).twice
    Oxidized::API::WebApp.any_instance.stubs(:erb).raises(RuntimeError, 'template broken')

    get '/raise'

    _(last_response.status).must_equal 500
    _(last_response.content_type).must_include 'text/plain'
    _(last_response.body).must_equal 'Internal Server Error'
  end
end
