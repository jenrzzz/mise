class RecipesController < ApplicationController
  before_action :set_recipe, only: %i[show edit update destroy refine]
  before_action :set_household

  def index
    @recipes = @household.recipes
                         .includes(:tags, recipe_ingredients: :ingredient)
                         .search(params[:q])
                         .recent

    # Filter by tag if specified
    if params[:tag].present?
      @recipes = @recipes.with_tag(params[:tag])
    end

    # Filter by tag category (cuisine, dietary, effort, etc.)
    if params[:category].present?
      @recipes = @recipes.with_tag_category(params[:category])
    end

    # Quick filter for 30 minutes or less
    if params[:quick].present?
      @recipes = @recipes.quick
    end

    @recipes = @recipes.page(params[:page]).per(12) if @recipes.respond_to?(:page)

    # Load available tags for filter UI
    @filter_tags = Tag.where(category: %w[dietary effort cuisine]).order(:category, :name)
  end

  def show
    # @recipe is already set by before_action, eager load associations
  end

  def new
    @recipe = @household.recipes.build
    @recipe.servings = 4 # sensible default
    @manual = params[:manual].present? || !RecipeAI.configured?
  end

  # AI-first intake: freeform text, a URL, or rough notes -> saved recipe.
  # JSON is the iOS share extension (ios/MiseShare), which shows one line and
  # leaves the progress page for later.
  def capture
    @input = params[:input].to_s.strip

    unless RecipeAI.configured?
      message = "AI capture needs an Anthropic API key (set ANTHROPIC_API_KEY)."
      return respond_to do |format|
        format.html { redirect_to new_recipe_path(manual: 1), alert: "#{message} Here's the manual form instead." }
        format.json { render json: { error: message }, status: :service_unavailable }
      end
    end

    if @input.blank?
      message = "Give me something to work with — paste a recipe, a link, or describe the dish"
      return respond_to do |format|
        format.html do
          flash.now[:alert] = message
          @recipe = @household.recipes.build(servings: 4)
          @manual = false
          render :new, status: :unprocessable_entity
        end
        format.json { render json: { error: message }, status: :unprocessable_entity }
      end
    end

    capture = @household.recipe_captures.create!(input: @input)
    RecipeCaptureJob.perform_later(capture.id)

    respond_to do |format|
      format.html { redirect_to recipe_capture_path(capture), status: :see_other }
      format.json do
        render json: { id: capture.id, status: capture.status, url: recipe_capture_url(capture) }, status: :accepted
      end
    end
  end

  # Natural-language edits: "make it dairy-free", "double it", "it was 2 tbsp"
  def refine
    summary = RecipeAI::Refiner.new.refine!(@recipe, params[:instruction])
    redirect_to @recipe, notice: summary
  rescue RecipeAI::NotConfiguredError
    redirect_to edit_recipe_path(@recipe),
                alert: "AI refinement needs an Anthropic API key (set ANTHROPIC_API_KEY). You can edit by hand instead."
  rescue RecipeAI::Error, RubyLLM::Error, ActiveRecord::RecordInvalid => e
    redirect_to @recipe, alert: capture_error_message(e)
  end

  def create
    @recipe = @household.recipes.build(recipe_params)

    if @recipe.save
      redirect_to @recipe, notice: "Recipe created successfully."
    else
      @manual = true
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if @recipe.update(recipe_params)
      redirect_to @recipe, notice: "Recipe updated successfully."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @recipe.destroy
    redirect_to recipes_path, notice: "Recipe deleted."
  end

  private

  def capture_error_message(error)
    RecipeCapture.failure_message_for(error)
  end

  def set_recipe
    @recipe = Recipe.includes(:tags, recipe_ingredients: :ingredient, recipe_steps: [])
                    .find(params[:id])
  end

  def set_household
    # For MVP, use the default household
    # Later this will come from authentication
    @household = Household.first_or_create!(name: "My Household")
  end

  def recipe_params
    params.require(:recipe).permit(
      :title,
      :description,
      :servings,
      :prep_time_minutes,
      :cook_time_minutes,
      :total_time_minutes,
      :source_url,
      :source_notes,
      tag_ids: [],
      recipe_ingredients_attributes: [
        :id,
        :ingredient_id,
        :quantity,
        :unit,
        :preparation,
        :position,
        :optional,
        :_destroy
      ],
      recipe_steps_attributes: [
        :id,
        :position,
        :instruction,
        :duration_minutes,
        :_destroy
      ]
    )
  end
end
