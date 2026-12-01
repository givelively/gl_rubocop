# frozen_string_literal: true

require 'spec_helper'

# Checks the MagicNumbers cops as configured by this gem's default.yml
RSpec.describe 'MagicNumbers cops with default.yml' do # rubocop:disable RSpec/DescribeClass
  let(:config_path) { File.expand_path('../../../../default.yml', __dir__) }
  let(:config) do
    loaded = RuboCop::ConfigLoader.load_file(config_path)
    RuboCop::ConfigLoader.merge_with_default(loaded, config_path)
  end
  let(:cops) do
    RuboCop::Cop::Registry.global
                          .select { |cop| cop.department == :MagicNumbers }
                          .select { |cop| config.for_cop(cop)['Enabled'] }
                          .map { |cop| cop.new(config) }
  end

  def offenses_for(source, path: 'app/models/example.rb')
    file = File.join(Dir.pwd, path)
    processed_source = RuboCop::ProcessedSource.new(source, RUBY_VERSION.to_f, file)
    processed_source.config = config
    processed_source.registry = RuboCop::Cop::Registry.global
    RuboCop::Cop::Team.new(cops, config).investigate(processed_source).offenses.map(&:cop_name)
  end

  def method_source(body)
    <<~RUBY
      def example(bar)
        #{body}
      end
    RUBY
  end

  it 'loads rubocop-magic_numbers as a plugin' do
    expect(YAML.safe_load_file(config_path)['plugins']).to include('rubocop-magic_numbers')
  end

  # Mirrors RuboCop's "does not support ... parameter" check, which only warns
  it 'does not use parameters the cops do not support' do
    gem_path = Gem.loaded_specs['rubocop-magic_numbers'].full_gem_path
    gem_defaults = YAML.safe_load_file(File.join(gem_path, 'config/default.yml'))
    magic_number_cops = YAML.safe_load_file(config_path)
                            .select { |name, _| name.start_with?('MagicNumbers/') }
    unsupported = magic_number_cops.to_h do |name, settings|
      supported = RuboCop::ConfigValidator::COMMON_PARAMS + gem_defaults.fetch(name).keys
      [name, settings.keys - supported]
    end

    expect(unsupported.values.flatten).to be_empty, "Unsupported parameters: #{unsupported}"
  end

  it 'leaves NoAssignment disabled' do
    expect(config.for_cop('MagicNumbers/NoAssignment')['Enabled']).to be(false)
  end

  describe 'permitted values' do
    ['foo(0)', 'foo(1)', 'return 0', 'return 1'].each do |code|
      it "does not flag `#{code}`" do
        expect(offenses_for(method_source(code))).to be_empty
      end
    end
  end

  describe 'MagicNumbers/NoArgument' do
    ['foo(42)', 'foo(bar, 42)', 'foo([42])', 'foo(1..42)'].each do |code|
      it "flags `#{code}`" do
        expect(offenses_for(method_source(code))).to eq(['MagicNumbers/NoArgument'])
      end
    end
  end

  describe 'MagicNumbers/NoDefault' do
    ['def foo(x = 0); end', 'def foo(x = 42); end'].each do |code|
      it "flags `#{code}`" do
        expect(offenses_for(code)).to eq(['MagicNumbers/NoDefault'])
      end
    end
  end

  describe 'spec excludes' do
    %w[spec/models/example_spec.rb packs/foo/spec/models/example_spec.rb].each do |path|
      it "does not check #{path}" do
        source = "def foo(x = 42)\n  bar(42)\n  return 42\nend\n"
        expect(offenses_for(source, path: path)).to be_empty
      end
    end
  end
end
