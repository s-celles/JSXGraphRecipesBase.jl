using JSXGraphRecipesBase
using Test

# --- Test types ---

struct TestPoint2D
    x::Float64
    y::Float64
end

struct TestTriangle
    A::Tuple{Float64, Float64}
    B::Tuple{Float64, Float64}
    C::Tuple{Float64, Float64}
end

struct TestCircle2D
    cx::Float64
    cy::Float64
    r::Float64
end

struct NoRecipeType end

# --- Define recipes ---

@jsxrecipe function f(p::TestPoint2D; size=3, color="black")
    [ElementSpec(:point, p.x, p.y; size=size, strokeColor=color)]
end

@jsxrecipe function f(t::TestTriangle; color="blue")
    p1 = ElementSpec(:point, t.A[1], t.A[2]; name="A")
    p2 = ElementSpec(:point, t.B[1], t.B[2]; name="B")
    p3 = ElementSpec(:point, t.C[1], t.C[2]; name="C")
    [p1, p2, p3, ElementSpec(:polygon, p1, p2, p3; strokeColor=color)]
end

@jsxrecipe function f(c::TestCircle2D; color="black")
    center = ElementSpec(:point, c.cx, c.cy; visible=false)
    [center, ElementSpec(:circle, center, c.r; strokeColor=color)]
end

@testset "JSXGraphRecipesBase" begin
    @testset "ElementSpec construction" begin
        spec = ElementSpec(:point, 1, 2)
        @test spec.element_type == :point
        @test spec.parents == Any[1, 2]
        @test isempty(spec.attributes)

        spec2 = ElementSpec(:line, 0, 0; strokeColor="red", strokeWidth=2)
        @test spec2.element_type == :line
        @test spec2.parents == Any[0, 0]
        @test spec2.attributes[:strokeColor] == "red"
        @test spec2.attributes[:strokeWidth] == 2
    end

    @testset "ElementSpec equality" begin
        a = ElementSpec(:point, 1, 2; name="P")
        b = ElementSpec(:point, 1, 2; name="P")
        @test a == b

        c = ElementSpec(:point, 1, 3; name="P")
        @test a != c
    end

    @testset "ElementSpec show" begin
        spec = ElementSpec(:point, 1, 2; name="P")
        s = sprint(show, spec)
        @test contains(s, "ElementSpec(:point")
        @test contains(s, "name=P")
    end

    @testset "ElementSpec with ElementSpec parents" begin
        p1 = ElementSpec(:point, 0, 0)
        p2 = ElementSpec(:point, 1, 1)
        line_spec = ElementSpec(:line, p1, p2)
        @test line_spec.parents[1] === p1
        @test line_spec.parents[2] === p2
    end

    @testset "has_recipe" begin
        @test has_recipe(TestPoint2D)
        @test has_recipe(TestTriangle)
        @test has_recipe(TestCircle2D)
        @test !has_recipe(NoRecipeType)
        @test !has_recipe(Int)

        # Instance check
        @test has_recipe(TestPoint2D(1.0, 2.0))
        @test !has_recipe(42)
    end

    @testset "apply_recipe - TestPoint2D" begin
        p = TestPoint2D(3.0, 4.0)
        specs = apply_recipe(p)
        @test length(specs) == 1
        @test specs[1].element_type == :point
        @test specs[1].parents == Any[3.0, 4.0]
        @test specs[1].attributes[:size] == 3
        @test specs[1].attributes[:strokeColor] == "black"

        # With kwargs
        specs2 = apply_recipe(p; size=5, color="red")
        @test specs2[1].attributes[:size] == 5
        @test specs2[1].attributes[:strokeColor] == "red"
    end

    @testset "apply_recipe - TestTriangle" begin
        t = TestTriangle((0.0, 0.0), (3.0, 0.0), (1.5, 2.5))
        specs = apply_recipe(t)
        @test length(specs) == 4  # 3 points + 1 polygon
        @test specs[1].element_type == :point
        @test specs[2].element_type == :point
        @test specs[3].element_type == :point
        @test specs[4].element_type == :polygon
        @test specs[4].attributes[:strokeColor] == "blue"

        # Polygon parents are ElementSpec references
        @test specs[4].parents[1] === specs[1]
        @test specs[4].parents[2] === specs[2]
        @test specs[4].parents[3] === specs[3]
    end

    @testset "apply_recipe - TestCircle2D" begin
        c = TestCircle2D(1.0, 2.0, 3.0)
        specs = apply_recipe(c)
        @test length(specs) == 2  # center point + circle
        @test specs[1].element_type == :point
        @test specs[1].attributes[:visible] == false
        @test specs[2].element_type == :circle
        @test specs[2].parents[1] === specs[1]  # center reference
        @test specs[2].parents[2] == 3.0         # radius

        # With color kwarg
        specs2 = apply_recipe(c; color="green")
        @test specs2[2].attributes[:strokeColor] == "green"
    end

    @testset "apply_recipe - no recipe" begin
        @test_throws MethodError apply_recipe(42)
        @test_throws MethodError apply_recipe(NoRecipeType())
    end

    @testset "@jsxrecipe macro errors" begin
        # These should fail at macro expansion time
        @test_throws LoadError eval(Meta.parse("""
            @jsxrecipe 42
        """))

        @test_throws LoadError eval(Meta.parse("""
            @jsxrecipe function f(x)
                [ElementSpec(:point, x, 0)]
            end
        """))
    end
end
