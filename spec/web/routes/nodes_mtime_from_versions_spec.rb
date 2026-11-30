require_relative '../../spec_helper'
require 'json'

describe 'mtime_from_versions in the node list' do
  include Rack::Test::Methods

  def app
    Oxidized::API::WebApp
  end

  def mtimes
    JSON.parse(last_response.body).to_h { |node| [node['name'], node['mtime']] }
  end

  before do
    @time = Time.at(1_738_781_340)
    @versions = [{ oid: 'C006', time: @time }, { oid: 'C003', time: Time.at(1_738_778_580) }]
    @nodes = mock('Oxidized::Nodes')
    @nodes.expects(:list).returns(
      [{ name: 'sw1', model: 'ios', mtime: nil },
       { name: 'sw2', model: 'ios', mtime: 'unknown', group: 'group1' },
       { name: 'sw3', model: 'ios', mtime: 'mtime', group: 'group1' },
       { name: 'sw4', model: 'ios', mtime: nil, group: 'default' }]
    )
    app.set(:nodes, @nodes)
  end

  describe 'when disabled' do
    it 'does not read the versions' do
      app.set(:configuration, { hide_node_vars: [], mtime_from_versions: false })
      @nodes.expects(:version).never

      get '/nodes.json'

      _(last_response.ok?).must_equal true
      _(mtimes).must_equal({ 'sw1' => nil, 'sw2' => 'unknown', 'sw3' => 'mtime', 'sw4' => nil })
    end
  end

  describe 'when enabled' do
    before do
      app.set(:configuration, { hide_node_vars: [], mtime_from_versions: true })
    end

    it 'sets an unknown mtime to the time of the newest version' do
      @nodes.expects(:version).with('sw1', nil).returns(@versions)
      @nodes.expects(:version).with('sw2', 'group1').returns(@versions)
      @nodes.expects(:version).with('sw3', anything).never
      @nodes.expects(:version).with('sw4', 'default').returns(@versions)

      get '/nodes.json'

      _(last_response.ok?).must_equal true
      _(mtimes).must_equal({ 'sw1' => @time.to_s, 'sw2' => @time.to_s, 'sw3' => 'mtime', 'sw4' => @time.to_s })
    end

    it 'keeps the mtime when the output has no versions' do
      @nodes.expects(:version).with('sw1', nil).returns('not supported')
      @nodes.expects(:version).with('sw2', 'group1').returns([])
      @nodes.expects(:version).with('sw4', 'default').returns([{ oid: 'C001' }])

      get '/nodes.json'

      _(last_response.ok?).must_equal true
      _(mtimes).must_equal({ 'sw1' => nil, 'sw2' => 'unknown', 'sw3' => 'mtime', 'sw4' => nil })
    end

    it 'sets the mtime in the filtered node list' do
      @nodes.expects(:version).with('sw1', nil).returns(@versions)
      @nodes.expects(:version).with('sw4', 'default').returns(@versions)

      get '/nodes/group/default.json'

      _(last_response.ok?).must_equal true
      _(mtimes).must_equal({ 'sw1' => @time.to_s, 'sw4' => @time.to_s })
    end
  end
end
