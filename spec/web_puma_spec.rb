require_relative 'spec_helper'
require 'net/http'
require 'socket'

describe 'Oxidized::API::Web puma options' do
  def start_server(app)
    options = Oxidized::API::Web.puma_options.merge(log_writer: Puma::LogWriter.null)
    @server = Puma::Server.new(app, nil, options)
    @server.add_tcp_listener '127.0.0.1', 0
    @port = @server.connected_ports.first
    @server.run
  end

  after do
    @server&.stop(true)
  end

  it 'does not show the backtrace of an exception in the app and logs it' do
    Oxidized::API::Web.logger.expects(:error).with do |message, error|
      message == 'Puma: GET /boom' && error.is_a?(RuntimeError) && error.message == 'boom'
    end
    start_server(->(_env) { raise 'boom' })

    response = Net::HTTP.get_response(URI("http://127.0.0.1:#{@port}/boom"))

    _(response.code).must_equal '500'
    _(response.body).must_equal 'Internal Server Error'
  end

  it 'does not show the backtrace of an error while writing the response' do
    Oxidized::API::Web.logger.expects(:error).with do |_message, error|
      error.is_a?(NoMethodError)
    end
    # A Hash is not a valid body chunk and fails in puma
    start_server(->(_env) { [200, {}, [{ 'a' => 1 }]] })

    response = Net::HTTP.get_response(URI("http://127.0.0.1:#{@port}/"))

    _(response.code).must_equal '500'
    _(response.body).must_equal 'Internal Server Error'
  end

  it 'returns the status of invalid requests and logs a warning' do
    Oxidized::API::Web.logger.expects(:warn)
    start_server(->(_env) { [200, {}, ['ok']] })

    socket = TCPSocket.new('127.0.0.1', @port)
    socket.write "INVALID\r\n\r\n"
    response = socket.read
    socket.close

    _(response).must_match %r{\AHTTP/1.[01] 400}
    _(response).must_match(/Bad Request\z/)
  end
end
