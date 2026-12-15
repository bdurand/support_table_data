# frozen_string_literal: true

require "spec_helper"

RSpec.describe SupportTableData do
  let(:red) { Color.find_by(name: "Red") }
  let(:green) { Color.find_by(name: "Green") }
  let(:blue) { Color.find_by(name: "Blue") }
  let(:yellow) { Color.find_by(name: "Yellow") }
  let(:purple) { Color.find_by(name: "Purple") }
  let(:light_gray) { Color.find_by(name: "Light Gray") }
  let(:dark_gray) { Color.find_by(name: "Dark Gray") }
  let(:white) { Color.find_by(name: "White") }

  describe "sync_table_data!" do
    it "loads data from YAML, JSON, or CSV files" do
      Hue.sync_table_data!
      Group.sync_table_data!
      Color.sync_table_data!

      expect(red.id).to eq 1
      expect(red.value).to eq 0xFF0000

      expect(green.id).to eq 2
      expect(green.value).to eq 0x00FF00

      expect(blue.id).to eq 3
      expect(blue.value).to eq 0x0000FF

      expect(yellow.id).to eq 11
      expect(yellow.value).to eq 0xFFFF00

      expect(white.id).to eq 14
      expect(white.value).to eq 0xFFFFFF
    end

    it "updates existing has many data if the association is autosaved" do
      Hue.sync_table_data!
      Group.sync_table_data!
      Color.sync_table_data!
      Color.find_by(name: "Dark Gray").aliases.destroy_all
      Color.sync_table_data!
      expect(Color.find_by(name: "Dark Gray").aliases.pluck(:name)).to match_array ["Gunmetal", "Charcoal"]
    end

    it "creates records with the correct single table inheritance type" do
      Polygon.sync_table_data!
      expect(Polygon.triangle).to be_a Triangle
      expect(Polygon.rectangle).to be_a Rectangle
      expect(Polygon.pentagon).to be_a Polygon
    end

    it "honors the single table inheritance column when creating new records" do
      allow(Polygon).to receive(:support_table_data).and_return([
        {"name" => "Triangle", "type" => "Triangle", "side_count" => 4}
      ])
      expect { Polygon.sync_table_data! }.to raise_error(SupportTableData::ValidationError)
    end

    it "reraises validation errors with more context" do
      allow(Color).to receive(:support_table_data).and_return([
        {"id" => 20, "name" => nil, "hex" => "0x123456"}
      ])
      expect { Color.sync_table_data! }.to raise_error(SupportTableData::ValidationError, /Validation failed for Color with id: 20 - Name can't be blank/)
    end

    it "updates attributes that are locked with the attribute_guard gem" do
      Texture.sync_table_data!
      Texture.where(name: "smooth").update_all(label: "Changed")
      Texture.sync_table_data!
      expect(Texture.find_by!(name: "smooth").label).to eq "Smooth"
    end

    it "saves changes on a model that uses the attribute_guard gem with no locked attributes", if: defined?(AttributeGuard) do
      Texture.sync_table_data!
      Texture.where(id: 1).update_all(name: "changed")
      allow(Texture).to receive(:locked_attribute_names).and_return([])
      Texture.sync_table_data!
      expect(Texture.find(1).name).to eq "smooth"
    end

    it "does not delete extra rows by default" do
      Group.sync_table_data!
      extra = Group.new(name: "extra")
      extra.group_id = 99
      extra.save!
      Group.sync_table_data!
      expect(Group.find_by(group_id: 99)).to eq extra
    end

    it "deletes extra rows not in the data files when delete_missing is true" do
      Group.sync_table_data!
      extra = Group.new(name: "extra")
      extra.group_id = 99
      extra.save!
      expect(Group.find_by(group_id: 99)).to eq extra
      Group.sync_table_data!(delete_missing: true)
      expect(Group.find_by(group_id: 99)).to be_nil
    end

    it "does not delete rows that are in the data files when delete_missing is true" do
      Group.sync_table_data!(delete_missing: true)
      expect(Group.count).to eq 3
      expect(Group.pluck(:name)).to match_array ["primary", "secondary", "gray"]
    end

    it "refuses to delete all rows when delete_missing is true and the data files contain no rows" do
      Group.sync_table_data!
      allow(Group).to receive(:support_table_data).and_return([])
      expect { Group.sync_table_data!(delete_missing: true) }.to raise_error(ArgumentError, /Refusing to sync Group/)
      expect(Group.count).to eq 3
    end

    it "does not raise on empty data files with delete_missing when the table is already empty" do
      Invalid.delete_all
      allow(Invalid).to receive(:support_table_data).and_return([])
      expect(Invalid.sync_table_data!(delete_missing: true)).to eq []
    end

    it "returns an empty array if the table does not exist" do
      allow(Group).to receive(:table_exists?).and_return(false)
      expect(Group.sync_table_data!).to eq []
    end

    it "retries once if a concurrent sync inserted the same rows" do
      calls = 0
      allow(Group).to receive(:transaction).and_wrap_original do |original, *args, &block|
        calls += 1
        raise ActiveRecord::RecordNotUnique.new("duplicate key") if calls == 1
        original.call(*args, &block)
      end
      events = []
      subscriber = ActiveSupport::Notifications.subscribe("support_table_data.sync") { |*args| events << args }
      begin
        expect(Group.sync_table_data!.size).to eq 3
      ensure
        ActiveSupport::Notifications.unsubscribe(subscriber)
      end

      expect(calls).to eq 2
      # The retry is an implementation detail; one call emits one event.
      expect(events.size).to eq 1
    end

    it "reraises the error if the retried sync also hits a uniqueness violation" do
      calls = 0
      allow(Group).to receive(:transaction) do
        calls += 1
        raise ActiveRecord::RecordNotUnique.new("duplicate key")
      end
      expect { Group.sync_table_data! }.to raise_error(ActiveRecord::RecordNotUnique)
      expect(calls).to eq 2
    end
  end

  describe "sync_all!" do
    it "loads data from YAML, JSON, or CSV files" do
      SupportTableData.sync_all!

      expect(red.id).to eq 1
      expect(red.value).to eq 0xFF0000

      expect(green.id).to eq 2
      expect(green.value).to eq 0x00FF00

      expect(blue.id).to eq 3
      expect(blue.value).to eq 0x0000FF

      expect(yellow.id).to eq 11
      expect(yellow.value).to eq 0xFFFF00

      expect(white.id).to eq 14
      expect(white.value).to eq 0xFFFFFF
    end

    it "updates existing data from the values in the data files" do
      color = Color.new(name: "Pink", comment: "on the reddish side")
      color.id = 1
      color.save!
      SupportTableData.sync_all!
      color.reload
      expect(color.name).to eq "Red"
      expect(color.value).to eq 0xFF0000
      expect(color.comment).to eq "on the reddish side"
    end

    it "does not delete extra rows not in the data files" do
      color = Color.new(name: "Pink")
      color.id = 10
      color.save!
      SupportTableData.sync_all!
      expect(Color.find_by(id: 10)).to eq color
    end

    it "deletes extra rows not in the data files when delete_missing is true" do
      SupportTableData.sync_all!
      extra = Group.new(name: "extra")
      extra.group_id = 99
      extra.save!
      expect(Group.find_by(group_id: 99)).to eq extra
      SupportTableData.sync_all!(delete_missing: true)
      expect(Group.find_by(group_id: 99)).to be_nil
    end

    it "combines data when a record is defined across multiple data files" do
      SupportTableData.sync_all!
      expect(purple.name).to eq "Purple"
      expect(purple.value).to eq 0x800080
    end

    it "returns a list of changes" do
      changes = Group.sync_table_data!
      expect(changes).to eq([
        {"group_id" => [nil, 1], "name" => [nil, "primary"]},
        {"group_id" => [nil, 2], "name" => [nil, "secondary"]},
        {"group_id" => [nil, 3], "name" => [nil, "gray"]}
      ])
      expect(Group.sync_table_data!).to eq([])

      all_changes = SupportTableData.sync_all!
      expect(all_changes[Group]).to eq([])
      expect(all_changes[Hue]).to_not eq([])
      expect(all_changes[Color]).to_not eq([])
    end

    it "can be called with a list of classes to include" do
      expect { SupportTableData.sync_all!(Color) }.to_not raise_error
    end

    it "ignores anonomous classes" do
      Class.new(ActiveRecord::Base)
      expect { SupportTableData.sync_all! }.to_not raise_error
    end
  end

  describe "named instances" do
    it "defines class methods to load records by a column value" do
      SupportTableData.sync_all!
      expect(Color.red).to eq red
      expect(Color.blue).to eq blue
    end

    it "raises an error if the instance doesn't exist" do
      expect { Color.red }.to raise_error(ActiveRecord::RecordNotFound)
    end

    it "can load an instance by name" do
      SupportTableData.sync_all!
      expect(Color.named_instance("red")).to eq red
      expect(Color.named_instance(:red)).to eq red
      expect { Color.named_instance("pink") }.to raise_error(ActiveRecord::RecordNotFound)
    end

    it "defines predicate methods for comparing an attribute" do
      SupportTableData.sync_all!
      expect(red.red?).to eq true
      expect(red.blue?).to eq false
    end

    it "does not define helper methods when the name begins with an underscore" do
      expect(Color.respond_to?(:_)).to eq false
      expect(red.respond_to?(:_?)).to eq false
    end

    it "raises an error if the method is already defined" do
      expect { Invalid.add_support_table_data("invalid.yml") }.to raise_error(ArgumentError)
    end

    it "casts the data file value when comparing in predicate methods" do
      Size.sync_table_data!
      small = Size.find_by!(name: "small")
      expect(small.id).to eq 1
      expect(small.small?).to eq true
      expect(small.medium?).to eq false
    end

    it "supports YAML aliases and date values in data files" do
      medium = Size.named_instance_data("medium")
      expect(medium["active"]).to eq true
      expect(medium["introduced_on"]).to eq Date.new(2020, 1, 15)
      expect(medium["label"]).to eq "Medium"
    end

    it "redefines attribute helpers when a later data file overrides an attribute" do
      expect(Size.small_label).to eq "Small"
      expect(Size.large_label).to eq "Large"
    end

    it "defines attribute helpers for values that have no literal representation in ruby source" do
      expect(Size.small_introduced_on).to eq Date.new(2020, 1, 15)
      expect(Size.large_introduced_on).to eq Date.new(2021, 6, 30)
    end

    it "returns frozen values from attribute helpers" do
      expect(Size.small_label).to be_frozen
      expect(Size.small_introduced_on).to be_frozen
    end

    it "syncs overridden attributes to the existing record instead of creating a new one" do
      Size.sync_table_data!
      expect(Size.count).to eq 3
      expect(Size.find(3).label).to eq "Large"
      expect(Size.large_label).to eq Size.find(3).label
    end
  end

  describe "single table inheritance" do
    it "shares support table state with subclasses" do
      expect(Rectangle.instance_names).to eq Polygon.instance_names
      expect(Rectangle.instance_keys).to eq Polygon.instance_keys
    end

    it "determines protected instances for subclass records" do
      Polygon.sync_table_data!
      expect(Polygon.rectangle.protected_instance?).to eq true
      expect(Triangle.new(name: "Scalene").protected_instance?).to eq false
    end

    it "protects subclass records regardless of the type in the data files" do
      # Syncing matches existing rows on just the key attribute, so a record with a key value
      # from the data files will be overwritten no matter what type it currently has.
      expect(Triangle.new(name: "Rectangle").protected_instance?).to eq true
    end

    it "does not delete rows managed by a subclass' data files when delete_missing is true" do
      base_class = Class.new(ActiveRecord::Base) do
        include SupportTableData

        self.table_name = "colors"
      end
      subclass = Class.new(base_class)
      base_class.add_support_table_data("colors/named_colors.yml")
      subclass.add_support_table_data("colors/colors.json")

      subclass.sync_table_data!
      expect(base_class.where(id: [1, 3, 8, 9]).count).to eq 4

      unmanaged = base_class.new
      unmanaged.id = 99
      unmanaged.save!

      base_class.sync_table_data!(delete_missing: true)

      # Rows 8 and 9 are only in the subclass' data file, but they still live in this table.
      expect(base_class.where(id: [8, 9]).count).to eq 2
      expect(base_class.exists?(99)).to eq false
    end

    it "includes data files added to subclasses when called on the base class" do
      base_class = Class.new(ActiveRecord::Base) do
        include SupportTableData

        self.table_name = "colors"
      end
      subclass = Class.new(base_class)
      base_class.add_support_table_data("colors/named_colors.yml")

      light_gray = base_class.new
      light_gray.id = 8
      expect(base_class.protected_instance?(light_gray)).to eq false
      expect(base_class.instance_keys).to_not include 8

      # Rows from a subclass' data files live in the same table, so the base class needs to
      # know about them as well.
      subclass.add_support_table_data("colors/colors.json")
      expect(base_class.protected_instance?(light_gray)).to eq true
      expect(base_class.instance_keys).to include 8
    end

    it "picks up data files added to the base class after a subclass memoized its values" do
      base_class = Class.new(ActiveRecord::Base) do
        include SupportTableData

        self.table_name = "colors"
      end
      subclass = Class.new(base_class)
      base_class.add_support_table_data("colors/named_colors.yml")

      light_gray = subclass.new
      light_gray.id = 8
      expect(subclass.protected_instance?(light_gray)).to eq false
      expect(subclass.instance_keys).to_not include 8

      base_class.add_support_table_data("colors/colors.json")
      expect(subclass.protected_instance?(light_gray)).to eq true
      expect(subclass.instance_keys).to include 8
    end

    context "when a subclass has not been loaded yet" do
      # A subclass that has not been loaded yet is not in `descendants`, so the base class has
      # no way to know about its data files up front. Ruby cannot unload the subclass once the
      # spec suite has referenced it, so the base class is instead limited to its own data files
      # to reproduce what it can see in that situation. Reading a row resolves its class from
      # the type column, and that is what makes the row identifiable as one the subclass owns.
      #
      # The override has to be defined on the singleton class rather than stubbed: the subclass
      # inherits the singleton method and must still get the real implementation.
      before do
        Square.sync_table_data!
        Shape.sync_table_data!

        shape_files = Shape.send(:support_table_data_files)
        Shape.singleton_class.send(:define_method, :support_table_data_files_with_descendants) do
          (self == Shape) ? shape_files : super()
        end
      end

      after do
        Shape.singleton_class.send(:remove_method, :support_table_data_files_with_descendants)
      end

      it "keeps rows managed by the subclass' data files when delete_missing is true" do
        unmanaged = Shape.new
        unmanaged.name = "Blob"
        unmanaged.save!

        Shape.sync_table_data!(delete_missing: true)

        expect(Shape.where(name: "Square").count).to eq 1
        expect(Shape.where(name: "Circle").count).to eq 1
        expect(Shape.where(name: "Blob").count).to eq 0
      end

      it "deletes subclass rows that are not in any data file" do
        orphan = Square.new
        orphan.name = "Rhombus"
        orphan.save!

        Shape.sync_table_data!(delete_missing: true)

        expect(Shape.where(name: "Rhombus").count).to eq 0
        expect(Shape.where(name: "Square").count).to eq 1
      end

      it "reports subclass managed rows as protected from the base class" do
        square = Shape.find_by!(name: "Square")

        expect(Shape.protected_instance?(square)).to eq true
      end
    end
  end

  describe "instance_names" do
    it "gets a list of instance names" do
      expect(Color.instance_names).to match_array ["black", "blue", "red", "green"]
    end
  end

  describe "instance_keys" do
    it "gets a list of key attribute values for all instances" do
      expect(Color.instance_keys).to match_array [1, 3, 12, 14, 2, 13, 4, 9, 8, 10, 11]
    end
  end

  describe "named_instance_attribute_helpers" do
    it "adds helper methods for each attribute on named instances" do
      expect(Group.primary_group_id).to eq 1
      expect(Group.secondary_group_id).to eq 2
      expect(Group.gray_group_id).to eq 3
      expect(Group.primary_name).to eq "primary"
      expect(Group.secondary_name).to eq "secondary"
      expect(Group.gray_name).to eq "gray"
    end

    it "is idempotent when called again with an attribute that is already registered" do
      expect { Group.named_instance_attribute_helpers(:name) }.to_not raise_error
      expect(Group.primary_name).to eq "primary"
      expect(Group.support_table_attribute_helpers).to match_array ["group_id", "name"]
    end

    it "can get a list of the defined attribute helpers" do
      expect(Group.support_table_attribute_helpers).to match_array ["group_id", "name"]
      expect(Color.support_table_attribute_helpers).to match_array []
    end

    it "returns frozen values" do
      expect(Group.primary_group_id).to be_frozen
      expect(Group.primary_name).to be_frozen
    end
  end

  describe "protected_instance?" do
    it "returns true if the instance came from a data file" do
      red = Color.new
      red.id = 1
      orange = Color.new
      orange.id = 11
      brown = Color.new
      brown.id = 50
      expect(red.protected_instance?).to eq true
      expect(orange.protected_instance?).to eq true
      expect(brown.protected_instance?).to eq false
    end

    it "picks up instances from data files added after the protected keys were memoized" do
      klass = Class.new(ActiveRecord::Base) do
        include SupportTableData

        self.table_name = "colors"
      end
      klass.add_support_table_data("colors/named_colors.yml")

      light_gray = klass.new
      light_gray.id = 8
      expect(light_gray.protected_instance?).to eq false

      klass.add_support_table_data("colors/colors.json")
      expect(light_gray.protected_instance?).to eq true
    end
  end

  describe "support_table_classes" do
    it "gets a list of all loaded support table classes with dependencies listed first" do
      expect(SupportTableData.support_table_classes).to eq [Shade, Group, Hue, Color, Invalid, Polygon, Shape, Size, Square, Texture]
    end
  end

  describe "support_table_data" do
    it "returns an array with all the attributes" do
      data = Color.support_table_data
      expect(data.size).to eq 11
      expect(data).to include({
        "id" => 1,
        "name" => "Red",
        "hex" => "0xFF0000",
        "group_name" => "primary",
        "hue_name" => "red"
      })
    end

    it "merges overrides for a named instance that do not repeat the key attribute" do
      data = Size.support_table_data
      expect(data.size).to eq 3
      expect(data).to include({
        "id" => 3,
        "name" => "large",
        "label" => "Large",
        "active" => false,
        "introduced_on" => Date.new(2021, 6, 30)
      })
    end

    it "returns a fresh copy every call" do
      data_1 = Color.support_table_data
      data_2 = Color.support_table_data
      expect(data_1.object_id).to_not eq data_2.object_id
      expect(data_1.map(&:object_id)).to_not match_array data_2.map(&:object_id)
      expect(data_1.map { |attributes| attributes.values.map(&:object_id) }.flatten).to_not match_array data_2.map { |attributes| attributes.values.map(&:object_id) }.flatten
    end
  end

  describe "named_instance_data" do
    it "returns a hash of the named instances" do
      data = Color.named_instance_data("red")
      expect(data["name"]).to eq "Red"
    end

    it "can use a symbol as the name" do
      data = Color.named_instance_data(:red)
      expect(data["name"]).to eq "Red"
    end

    it "returns a fresh copy every call" do
      data_1 = Color.named_instance_data("red")
      data_2 = Color.named_instance_data("red")
      expect(data_1.object_id).to_not eq data_2.object_id
      expect(data_1.values.map(&:object_id)).to_not match_array data_2.values.map(&:object_id)
    end
  end
end
