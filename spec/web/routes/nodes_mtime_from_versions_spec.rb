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
    @api = mock('Oxidized::Extensions::API').responds_like(Oxidized::Extensions::API)
    @api.expects(:nodes).returns(
      [{ name: 'sw1', model: 'ios', mtime: nil },
       { name: 'sw2', model: 'ios', mtime: 'unknown', group: 'group1' },
       { name: 'sw3', model: 'ios', mtime: 'mtime', group: 'group1' },
       { name: 'sw4', model: 'ios', mtime: nil, group: 'default' }]
    )
    app.set(:api, @api)
  end

  describe 'when disabled' do
    it 'does not read the versions' do
      app.set(:configuration, { hide_node_vars: [], mtime_from_versions: false })
      @api.expects(:stored_versions).never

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
      @api.expects(:stored_versions).with('sw1', group: nil).returns(@versions)
      @api.expects(:stored_versions).with('sw2', group: 'group1').returns(@versions)
      @api.expects(:stored_versions).with('sw3', group: anything).never
      @api.expects(:stored_versions).with('sw4', group: 'default').returns(@versions)

      get '/nodes.json'

      _(last_response.ok?).must_equal true
      _(mtimes).must_equal({ 'sw1' => @time.to_s, 'sw2' => @time.to_s, 'sw3' => 'mtime', 'sw4' => @time.to_s })
    end

    it 'keeps the mtime when the output has no versions' do
      @api.expects(:stored_versions).with('sw1', group: nil)
          .raises(Oxidized::NotSupported, 'output Oxidized::Output::File does not support version')
      @api.expects(:stored_versions).with('sw2', group: 'group1').returns([])
      @api.expects(:stored_versions).with('sw4', group: 'default').returns([{ oid: 'C001' }])

      get '/nodes.json'

      _(last_response.ok?).must_equal true
      _(mtimes).must_equal({ 'sw1' => nil, 'sw2' => 'unknown', 'sw3' => 'mtime', 'sw4' => nil })
    end

    it 'keeps the mtime of a node without stored configuration' do
      @api.expects(:stored_versions).with('sw1', group: nil).raises(Oxidized::ConfigNotFound, 'no configuration')
      @api.expects(:stored_versions).with('sw2', group: 'group1').raises(Oxidized::NodeNotFound, 'removed meanwhile')
      @api.expects(:stored_versions).with('sw4', group: 'default').returns(@versions)

      get '/nodes.json'

      _(last_response.ok?).must_equal true
      _(mtimes).must_equal({ 'sw1' => nil, 'sw2' => 'unknown', 'sw3' => 'mtime', 'sw4' => @time.to_s })
    end

    it 'sets the mtime in the filtered node list' do
      @api.expects(:stored_versions).with('sw1', group: nil).returns(@versions)
      @api.expects(:stored_versions).with('sw4', group: 'default').returns(@versions)

      get '/nodes/group/default.json'

      _(last_response.ok?).must_equal true
      _(mtimes).must_equal({ 'sw1' => @time.to_s, 'sw4' => @time.to_s })
    end
  end
end
