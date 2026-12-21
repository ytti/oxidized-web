require_relative '../../spec_helper'
require 'json'

describe Oxidized::API::WebApp do
  include Rack::Test::Methods

  def app
    Oxidized::API::WebApp
  end

  before do
    @api = mock('Oxidized::Extensions::API').responds_like(Oxidized::Extensions::API)
    @api.expects(:nodes).returns(
      [{ name: 'sw4', full_name: 'sw4', ip: '10.10.10.10', model: 'ios', time: 'time', mtime: 'mtime' },
       { name: 'sw5', full_name: 'sw5', ip: '10.10.10.5', model: 'ios', time: 'time', mtime: 'mtime' },
       { name: 'sw6', full_name: 'sw6', ip: '10.10.10.6', model: 'ios', time: 'time', mtime: 'mtime' },
       { name: 'sw7', full_name: 'group1/sw7', ip: '10.10.10.7', model: 'ios', time: 'time', mtime: 'mtime',
         group: 'group1' },
       { name: 'sw8', full_name: 'group1/sw8', ip: '10.10.10.8', model: 'aos', time: 'time', mtime: 'mtime',
         group: 'group1' },
       { name: 'sw9', ip: '10.10.10.9', model: 'aos', time: 'time', mtime: 'mtime', group: 'gr/oup1',
         full_name: 'gr/oup1/sw9' }]
    )
    app.set(:api, @api)
    app.set(:configuration, { hide_node_vars: [], mtime_from_versions: false })
  end

  describe '/nodes.?:format?' do
    it 'shows all nodes' do
      get '/nodes.json'

      _(last_response.ok?).must_equal true
      result = JSON.parse(last_response.body)
      _(result.length).must_equal 6
    end

    it 'lists the nodes with their links in the html view' do
      get '/nodes'

      _(last_response.ok?).must_equal true
      body = last_response.body
      _(body.scan(%r{<a href="/node/show/([^"]*)">([^<]*)</a>})).must_equal(
        [%w[sw4 sw4], %w[sw5 sw5], %w[sw6 sw6], %w[group1/sw7 sw7], %w[group1/sw8 sw8], %w[gr/oup1/sw9 sw9]]
      )
      _(body).must_include '<td>10.10.10.9</td>'
      _(body).must_include '<a href="/nodes/model/aos">aos</a>'
      _(body).must_include '<a href="/nodes/group/default">default</a>'
      _(body).must_include '<a href="/nodes/group/gr/oup1">gr/oup1</a>'
      _(body).must_include '<span class="visually-hidden">never</span>'
      _(body).must_include '<i class="bi bi-dash-circle text-body-secondary" title="never" aria-hidden="true"></i>'
      _(body).must_include 'href="/node/fetch/gr/oup1/sw9"'
      _(body).must_include 'href="/node/version?node_full=gr/oup1/sw9"'
      _(body).must_include 'href="/node/next/gr/oup1/sw9"'
    end

    it 'renders the html view for the format text' do
      get '/nodes.text'

      _(last_response.ok?).must_equal true
      _(last_response.content_type).must_include 'text/html'
      _(last_response.body).must_include '<a href="/node/show/sw4">sw4</a>'
    end
  end

  describe '/nodes/:filter/*' do
    it 'shows all nodes of a group' do
      get '/nodes/group/group1.json'

      _(last_response.ok?).must_equal true
      result = JSON.parse(last_response.body)
      _(result.length).must_equal 2
    end
    it 'shows all nodes of a group with /' do
      get '/nodes/group/gr/oup1.json'

      _(last_response.ok?).must_equal true
      result = JSON.parse(last_response.body)
      _(result.length).must_equal 1
    end
    it 'shows all nodes of a model' do
      get '/nodes/model/ios.json'

      _(last_response.ok?).must_equal true
      result = JSON.parse(last_response.body)
      _(result.length).must_equal 4
    end
    it 'shows all nodes of the default group' do
      get '/nodes/group/default.json'

      _(last_response.ok?).must_equal true
      result = JSON.parse(last_response.body)
      _(result.length).must_equal 3
    end
  end
end

describe Oxidized::API::WebApp do
  include Rack::Test::Methods

  def app
    Oxidized::API::WebApp
  end

  describe 'hide_node_vars in the node lists' do
    before do
      @vars = { enable: 'secret_enable', password: 'secret_password', location: 'dc1' }
      @api = mock('Oxidized::Extensions::API').responds_like(Oxidized::Extensions::API)
      @api.expects(:nodes).returns(
        [{ name: 'sw1', full_name: 'group1/sw1', model: 'ios', group: 'group1', vars: @vars },
         { name: 'sw2', full_name: 'sw2', model: 'ios', vars: nil }]
      )
      app.set(:api, @api)
      app.set(:configuration, { hide_node_vars: %i[enable password], mtime_from_versions: false })
    end

    it 'hides vars in /nodes.json' do
      get '/nodes.json'

      _(last_response.ok?).must_equal true
      result = JSON.parse(last_response.body)
      _(result[0]['vars']).must_equal({ 'enable' => '<hidden>', 'password' => '<hidden>', 'location' => 'dc1' })
      _(result[1]['vars']).must_be_nil
    end

    it 'hides vars in /nodes/group/<group>.json' do
      get '/nodes/group/group1.json'

      _(last_response.ok?).must_equal true
      result = JSON.parse(last_response.body)
      _(result.length).must_equal 1
      _(result[0]['vars']).must_equal({ 'enable' => '<hidden>', 'password' => '<hidden>', 'location' => 'dc1' })
    end

    it 'hides vars in /nodes/model/<model>.json' do
      get '/nodes/model/ios.json'

      _(last_response.ok?).must_equal true
      result = JSON.parse(last_response.body)
      _(result[0]['vars']['enable']).must_equal '<hidden>'
    end

    it 'does not modify the vars of the node in oxidized' do
      get '/nodes.json'

      _(@vars).must_equal({ enable: 'secret_enable', password: 'secret_password', location: 'dc1' })
    end
  end
end
