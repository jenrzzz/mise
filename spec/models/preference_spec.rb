require 'rails_helper'

RSpec.describe Preference do
  let(:household) { create(:household) }

  it "normalizes the member and subject, and refuses a member that is not a lowercase name" do
    pref = create(:preference, household: household, member: " Tessa ", subject: "  Cilantro ")

    expect(pref.member).to eq("tessa")
    expect(pref.subject).to eq("Cilantro")
    expect(build(:preference, household: household, member: "Tessa Smith")).not_to be_valid
    expect(build(:preference, household: household, kind: "whim")).not_to be_valid
  end

  it "is active until ended or until its date passes" do
    standing = create(:preference, household: household)
    passing = create(:preference, :craving, household: household, until_on: Date.current)
    lapsed = create(:preference, :craving, household: household, subject: "olives", until_on: Date.current - 1)
    ended = create(:preference, :ended, household: household, subject: "beets")

    expect(household.preferences.active).to contain_exactly(standing, passing)
    expect(household.preferences.ended).to contain_exactly(lapsed, ended)
    expect(lapsed).not_to be_active
    expect(passing).to be_active
  end

  it "finds the active preference that says the same thing, case aside" do
    pref = create(:preference, household: household, member: "tessa", kind: "dislike", subject: "Cilantro")
    create(:preference, :ended, household: household, member: "tessa", kind: "dislike", subject: "beets")

    expect(described_class.matching(member: "Tessa", kind: "dislike", subject: "cilantro")).to eq(pref)
    expect(described_class.matching(member: "tessa", kind: "dislike", subject: "beets")).to be_nil
  end

  it "ends rather than deletes, remembering who" do
    pref = create(:preference, household: household)

    pref.end!(by: "hob:marley")

    expect(pref.reload).not_to be_active
    expect(pref.ended_by).to eq("hob:marley")
    expect(described_class.exists?(pref.id)).to be(true)
  end

  it "reads as one line for the chefs" do
    pref = build(:preference, :craving, until_on: Date.new(2026, 10, 1), note: "the sour kind")

    expect(pref.to_s).to eq("craving: pickles (until Oct 1) — the sour kind")
    expect(build(:preference).to_s).to eq("dislike: cilantro")
  end
end
