# The kitchen companions: Chef Saffron and Maggie. Persona definitions live
# here; the conversation machinery is in Companions::Responder. In hob terms
# (~/Source/hob/DESIGN.md) these are personas whose prompt material will move
# to hob's conversation plane; mise keeps only the surface wiring.
module Companions
  Persona = Struct.new(:key, :name, :short_name, :emoji, :tagline, keyword_init: true)

  PERSONAS = {
    saffron: Persona.new(
      key: "saffron",
      name: "Chef Saffron",
      short_name: "Saffron",
      emoji: "🌶️",
      tagline: "Former Michelin chef. Technique, texture, and never underseasoned."
    ),
    maggie: Persona.new(
      key: "maggie",
      name: "Maggie",
      short_name: "Maggie",
      emoji: "🍲",
      tagline: "Saffron's mother. Forty years of dinner on the table, on budget, on time."
    )
  }.freeze
end
