require_relative '../../spec_helper'

# Test the helper methods of Oxidized::API::Helpers::Versions

describe Oxidized::API::WebApp do
  before do
    @webapp = Oxidized::API::WebApp.new
    @versions = [
      { oid: 'C006', time: Time.at(1_738_781_340) },
      { oid: 'C003', time: Time.at(1_738_778_580) },
      { oid: 'C001', time: Time.at(1_738_778_460) }
    ]
  end

  describe 'diff_base_version' do
    # private method => we must use send
    def base(oid, oid2)
      @webapp.helpers.send(:diff_base_version, @versions, oid, oid2)
    end

    it 'returns the version before oid without oid2' do
      _(base('C006', nil)).must_equal({ oid: 'C003', num: 2, time: Time.at(1_738_778_580) })
    end

    it 'returns oid2 when given' do
      _(base('C006', 'C001')).must_equal({ oid: 'C001', num: 1, time: Time.at(1_738_778_460) })
      _(base('C006', 'C006')).must_equal({ oid: 'C006', num: 3, time: Time.at(1_738_781_340) })
    end

    it 'returns nil for the oldest version without oid2' do
      _(base('C001', nil)).must_be_nil
    end

    it 'returns nil for unknown oids' do
      _(base('C999', nil)).must_be_nil
      _(base('C006', 'C999')).must_be_nil
    end
  end
end
