# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 8) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "bikes", force: :cascade do |t|
    t.string "code", null: false
    t.integer "daily_cents", null: false
    t.bigint "location_id"
    t.index ["code"], name: "index_bikes_on_code", unique: true
    t.index ["location_id"], name: "index_bikes_on_location_id"
    t.check_constraint "daily_cents > 0"
  end

  create_table "cancellations", force: :cascade do |t|
    t.bigint "reservation_id", null: false
    t.datetime "cancelled_at", null: false
    t.index ["reservation_id"], name: "index_cancellations_on_reservation_id", unique: true
  end

  create_table "charges", force: :cascade do |t|
    t.bigint "rental_id", null: false
    t.integer "amount_cents", null: false
    t.index ["rental_id"], name: "index_charges_on_rental_id", unique: true
    t.check_constraint "amount_cents > 0"
  end

  create_table "claims", force: :cascade do |t|
    t.bigint "policy_id", null: false
    t.string "status", null: false
    t.index ["policy_id"], name: "index_claims_on_policy_id", unique: true
    t.check_constraint "status::text = ANY (ARRAY['pending'::character varying, 'approved'::character varying, 'rejected'::character varying]::text[])"
  end

  create_table "corporate_accounts", force: :cascade do |t|
    t.string "name", null: false
  end

  create_table "exchanges", force: :cascade do |t|
    t.bigint "rental_id", null: false
    t.bigint "previous_bike_id", null: false
    t.bigint "replacement_bike_id", null: false
    t.index ["previous_bike_id"], name: "index_exchanges_on_previous_bike_id"
    t.index ["rental_id"], name: "index_exchanges_on_rental_id"
    t.index ["replacement_bike_id"], name: "index_exchanges_on_replacement_bike_id"
    t.check_constraint "previous_bike_id <> replacement_bike_id"
  end

  create_table "extensions", force: :cascade do |t|
    t.bigint "rental_id", null: false
    t.integer "days", null: false
    t.integer "amount_cents", null: false
    t.index ["rental_id"], name: "index_extensions_on_rental_id"
    t.check_constraint "days > 0 AND amount_cents > 0"
  end

  create_table "identity_checks", force: :cascade do |t|
    t.bigint "rider_id", null: false
    t.string "status", null: false
    t.index ["rider_id"], name: "index_identity_checks_on_rider_id", unique: true
    t.check_constraint "status::text = ANY (ARRAY['pending'::character varying, 'verified'::character varying, 'rejected'::character varying]::text[])"
  end

  create_table "inspections", force: :cascade do |t|
    t.bigint "rental_id", null: false
    t.boolean "damaged", null: false
    t.integer "late_days", null: false
    t.index ["rental_id"], name: "index_inspections_on_rental_id", unique: true
    t.check_constraint "late_days >= 0"
  end

  create_table "invoices", force: :cascade do |t|
    t.bigint "corporate_account_id", null: false
    t.bigint "rental_id", null: false
    t.integer "amount_cents", null: false
    t.string "status", null: false
    t.index ["corporate_account_id"], name: "index_invoices_on_corporate_account_id"
    t.index ["rental_id"], name: "index_invoices_on_rental_id", unique: true
    t.check_constraint "amount_cents > 0 AND (status::text = ANY (ARRAY['open'::character varying, 'paid'::character varying]::text[]))"
  end

  create_table "late_fees", force: :cascade do |t|
    t.bigint "rental_id", null: false
    t.integer "amount_cents", null: false
    t.index ["rental_id"], name: "index_late_fees_on_rental_id", unique: true
    t.check_constraint "amount_cents > 0"
  end

  create_table "locations", force: :cascade do |t|
    t.string "name", null: false
    t.boolean "insurance_required", default: false, null: false
    t.index ["name"], name: "index_locations_on_name", unique: true
  end

  create_table "memberships", force: :cascade do |t|
    t.bigint "rider_id", null: false
    t.integer "discount_percent", null: false
    t.index ["rider_id"], name: "index_memberships_on_rider_id", unique: true
    t.check_constraint "discount_percent >= 1 AND discount_percent <= 50"
  end

  create_table "partner_bookings", force: :cascade do |t|
    t.bigint "partner_id", null: false
    t.bigint "reservation_id", null: false
    t.string "external_id", null: false
    t.index ["partner_id", "external_id"], name: "index_partner_bookings_on_partner_id_and_external_id", unique: true
    t.index ["partner_id"], name: "index_partner_bookings_on_partner_id"
    t.index ["reservation_id"], name: "index_partner_bookings_on_reservation_id", unique: true
  end

  create_table "partners", force: :cascade do |t|
    t.string "name", null: false
  end

  create_table "payment_attempts", force: :cascade do |t|
    t.bigint "payment_id", null: false
    t.string "reference", null: false
    t.index ["payment_id"], name: "index_payment_attempts_on_payment_id"
    t.index ["reference"], name: "index_payment_attempts_on_reference", unique: true
  end

  create_table "payments", force: :cascade do |t|
    t.bigint "rental_id", null: false
    t.string "provider", null: false
    t.string "status", null: false
    t.integer "amount_cents", null: false
    t.index ["rental_id"], name: "index_payments_on_rental_id", unique: true
    t.check_constraint "amount_cents > 0 AND (provider::text = ANY (ARRAY['legacy'::character varying, 'modern'::character varying]::text[]))"
    t.check_constraint "status::text = ANY (ARRAY['authorized'::character varying, 'captured'::character varying, 'refunded'::character varying, 'failed'::character varying]::text[])"
  end

  create_table "policies", force: :cascade do |t|
    t.bigint "rental_id", null: false
    t.string "reference", null: false
    t.index ["rental_id"], name: "index_policies_on_rental_id", unique: true
  end

  create_table "quote_lines", force: :cascade do |t|
    t.bigint "quote_id", null: false
    t.string "kind", null: false
    t.integer "amount_cents", null: false
    t.index ["quote_id", "kind"], name: "index_quote_lines_on_quote_id_and_kind", unique: true
    t.index ["quote_id"], name: "index_quote_lines_on_quote_id"
  end

  create_table "quotes", force: :cascade do |t|
    t.bigint "rental_id", null: false
    t.string "status", null: false
    t.integer "total_cents", null: false
    t.index ["rental_id"], name: "index_quotes_on_rental_id", unique: true
    t.check_constraint "total_cents > 0 AND (status::text = ANY (ARRAY['draft'::character varying, 'finalized'::character varying]::text[]))"
  end

  create_table "refunds", force: :cascade do |t|
    t.bigint "payment_id", null: false
    t.integer "amount_cents", null: false
    t.index ["payment_id"], name: "index_refunds_on_payment_id"
    t.check_constraint "amount_cents > 0"
  end

  create_table "rental_events", force: :cascade do |t|
    t.bigint "rental_id", null: false
    t.string "kind", null: false
    t.index ["rental_id"], name: "index_rental_events_on_rental_id"
  end

  create_table "rentals", force: :cascade do |t|
    t.bigint "bike_id", null: false
    t.bigint "rider_id", null: false
    t.integer "days", null: false
    t.datetime "returned_at"
    t.bigint "reservation_id"
    t.index ["bike_id"], name: "index_rentals_on_bike_id"
    t.index ["bike_id"], name: "one_open_rental", unique: true, where: "(returned_at IS NULL)"
    t.index ["reservation_id"], name: "index_rentals_on_reservation_id", unique: true
    t.index ["rider_id"], name: "index_rentals_on_rider_id"
    t.check_constraint "days >= 1 AND days <= 14"
  end

  create_table "reservations", force: :cascade do |t|
    t.bigint "bike_id", null: false
    t.bigint "rider_id", null: false
    t.integer "days", null: false
    t.string "channel", null: false
    t.string "status", null: false
    t.index ["bike_id"], name: "index_reservations_on_bike_id"
    t.index ["rider_id"], name: "index_reservations_on_rider_id"
    t.check_constraint "channel::text = ANY (ARRAY['online'::character varying, 'partner'::character varying, 'walk_in'::character varying]::text[])"
    t.check_constraint "days >= 1 AND days <= 14"
    t.check_constraint "status::text = ANY (ARRAY['confirmed'::character varying, 'cancelled'::character varying, 'pending'::character varying]::text[])"
  end

  create_table "riders", force: :cascade do |t|
    t.string "name", null: false
    t.bigint "corporate_account_id"
    t.index ["corporate_account_id"], name: "index_riders_on_corporate_account_id"
  end

  add_foreign_key "bikes", "locations"
  add_foreign_key "cancellations", "reservations"
  add_foreign_key "charges", "rentals"
  add_foreign_key "claims", "policies"
  add_foreign_key "exchanges", "bikes", column: "previous_bike_id"
  add_foreign_key "exchanges", "bikes", column: "replacement_bike_id"
  add_foreign_key "exchanges", "rentals"
  add_foreign_key "extensions", "rentals"
  add_foreign_key "identity_checks", "riders"
  add_foreign_key "inspections", "rentals"
  add_foreign_key "invoices", "corporate_accounts"
  add_foreign_key "invoices", "rentals"
  add_foreign_key "late_fees", "rentals"
  add_foreign_key "memberships", "riders"
  add_foreign_key "partner_bookings", "partners"
  add_foreign_key "partner_bookings", "reservations"
  add_foreign_key "payment_attempts", "payments"
  add_foreign_key "payments", "rentals"
  add_foreign_key "policies", "rentals"
  add_foreign_key "quote_lines", "quotes"
  add_foreign_key "quotes", "rentals"
  add_foreign_key "refunds", "payments"
  add_foreign_key "rental_events", "rentals"
  add_foreign_key "rentals", "bikes"
  add_foreign_key "rentals", "reservations"
  add_foreign_key "rentals", "riders"
  add_foreign_key "reservations", "bikes"
  add_foreign_key "reservations", "riders"
  add_foreign_key "riders", "corporate_accounts"
end
