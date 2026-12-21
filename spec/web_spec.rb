require_relative 'spec_helper'

describe Oxidized::API::Web do
  it 'registers itself as the extension oxidized-web' do
    _(Oxidized::Extensions['oxidized-web']).must_equal Oxidized::API::Web
  end

  describe '#initialize' do
    it 'passes the parsed configuration to the web app' do
      Oxidized::API::WebApp.stubs(:set)
      Oxidized::API::WebApp.expects(:set).with(:configuration, has_entries(port: 3000, hide_node_vars: [:enable]))

      Oxidized::API::Web.new({ 'load' => true, 'port' => 3000, 'hide_node_vars' => ['enable'] })
    end
  end

  describe '#parse_configuration' do
    test_cases = [
      {
        configuration: {
          'load' => true,
          'listen' => '0.0.0.0',
          'port' => 3000,
          'url_prefix' => '/api',
          'vhosts' => ['example.com', 'test.com'],
          'hide_node_vars' => %w[enable password],
          'mtime_from_versions' => true
        },
        expected: { addr: '0.0.0.0', port: 3000, uri_prefix: '/api',
                    vhosts: ["example.com", "test.com"],
                    hide_node_vars: %i[enable password],
                    mtime_from_versions: true },
        description: 'all values provided'
      },
      {
        configuration: { 'load' => true },
        expected: { addr: '127.0.0.1', port: 8888, uri_prefix: '/',
                    vhosts: [], hide_node_vars: [], mtime_from_versions: false },
        description: 'all default values'
      },
      {
        configuration: { 'hide_node_vars' => 'enable' },
        expected: { addr: '127.0.0.1', port: 8888, uri_prefix: '/',
                    vhosts: [], hide_node_vars: [], mtime_from_versions: false },
        description: 'return an empty list when hide_node_vars not a hash'
      },
      {
        configuration: { 'url_prefix' => 'api/v2' },
        expected: { addr: '127.0.0.1', port: 8888, uri_prefix: '/api/v2',
                    vhosts: [], hide_node_vars: [], mtime_from_versions: false },
        description: 'add a leading / to url_prefix'
      },
      # The deprecated "rest: 127.0.0.1:3000/api", converted by oxidized
      {
        configuration: { 'load' => true, 'listen' => '127.0.0.1', 'port' => 3000, 'url_prefix' => 'api' },
        expected: { addr: '127.0.0.1', port: 3000, uri_prefix: '/api',
                    vhosts: [], hide_node_vars: [], mtime_from_versions: false },
        description: 'the deprecated rest configuration'
      },
      # The deprecated "rest: 127.0.0.1:3000/", converted by oxidized
      {
        configuration: { 'load' => true, 'listen' => '127.0.0.1', 'port' => 3000, 'url_prefix' => '' },
        expected: { addr: '127.0.0.1', port: 3000, uri_prefix: '/',
                    vhosts: [], hide_node_vars: [], mtime_from_versions: false },
        description: 'the deprecated rest configuration with an empty prefix'
      }
    ]

    test_cases.each do |test_case|
      it "should parse #{test_case[:description]} correctly" do
        result = Oxidized::API::Web.parse_configuration(test_case[:configuration])
        expect(result).must_equal test_case[:expected]
      end
    end
  end
end
