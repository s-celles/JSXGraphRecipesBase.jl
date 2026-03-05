"""
    JSXGraphRecipesBase

Lightweight interface package for defining JSXGraph.jl recipes.

External packages can depend on this package (instead of JSXGraph.jl itself)
to define how their custom types are rendered on a JSXGraph board via the
[`@jsxrecipe`](@ref) macro.

# Exports
- [`ElementSpec`](@ref): specification for a single JSXGraph element
- [`@jsxrecipe`](@ref): macro to define a recipe for a custom type
- [`apply_recipe`](@ref): apply the registered recipe for an object
- [`has_recipe`](@ref): check whether a recipe exists for a type

# Example

```julia
using JSXGraphRecipesBase

struct Triangle
    A::Tuple{Float64, Float64}
    B::Tuple{Float64, Float64}
    C::Tuple{Float64, Float64}
end

@jsxrecipe function f(t::Triangle; color="blue")
    p1 = ElementSpec(:point, t.A[1], t.A[2]; name="A")
    p2 = ElementSpec(:point, t.B[1], t.B[2]; name="B")
    p3 = ElementSpec(:point, t.C[1], t.C[2]; name="C")
    [p1, p2, p3, ElementSpec(:polygon, p1, p2, p3; strokeColor=color)]
end
```
"""
module JSXGraphRecipesBase

export ElementSpec, @jsxrecipe, apply_recipe, has_recipe

"""
    ElementSpec(element_type::Symbol, parents...; kwargs...)

Specification for a single JSXGraph element to be created by a recipe.

# Fields
- `element_type::Symbol`: JSXGraph element type (e.g., `:point`, `:line`, `:polygon`)
- `parents::Vector{Any}`: positional arguments for `board.create()` — may include
  numbers, strings, tuples, vectors, or references to other `ElementSpec` objects
- `attributes::Dict{Symbol, Any}`: keyword attributes (e.g., `color`, `name`)

An `ElementSpec` can reference another `ElementSpec` as a parent, enabling
element dependencies within a single recipe (e.g., a polygon referencing its
vertex points).

# Examples
```julia
# A simple point
ElementSpec(:point, 1, 2; name="P")

# A line referencing two point specs
p1 = ElementSpec(:point, 0, 0)
p2 = ElementSpec(:point, 1, 1)
l  = ElementSpec(:line, p1, p2; strokeColor="red")
```
"""
struct ElementSpec
    "JSXGraph element type (e.g., :point, :line, :circle)"
    element_type::Symbol
    "Positional arguments — may include other ElementSpec references"
    parents::Vector{Any}
    "Keyword attributes for the element"
    attributes::Dict{Symbol, Any}
end

function ElementSpec(element_type::Symbol, parents...; kwargs...)
    attrs = Dict{Symbol, Any}(kwargs...)
    return ElementSpec(element_type, collect(Any, parents), attrs)
end

function Base.:(==)(a::ElementSpec, b::ElementSpec)
    return a.element_type == b.element_type &&
           a.parents == b.parents &&
           a.attributes == b.attributes
end

function Base.show(io::IO, spec::ElementSpec)
    print(io, "ElementSpec(:$(spec.element_type), ")
    join(io, spec.parents, ", ")
    if !isempty(spec.attributes)
        print(io, "; ")
        first = true
        for (k, v) in spec.attributes
            first || print(io, ", ")
            print(io, "$k=$v")
            first = false
        end
    end
    print(io, ")")
end

"""
    apply_recipe(obj; kwargs...) -> Vector{ElementSpec}

Apply the registered recipe for the given object, returning a vector of
[`ElementSpec`](@ref) describing the JSXGraph elements to create.

This function is extended by [`@jsxrecipe`](@ref) definitions. Calling it
for a type without a recipe will throw a `MethodError`.
"""
function apply_recipe end

"""
    has_recipe(::Type{T}) -> Bool
    has_recipe(obj) -> Bool

Check whether a [`@jsxrecipe`](@ref) has been defined for the given type.

# Examples
```julia
has_recipe(Triangle)   # true  (after @jsxrecipe definition)
has_recipe(Int)        # false
has_recipe(my_obj)     # checks typeof(my_obj)
```
"""
has_recipe(::Type{T}) where {T} = hasmethod(apply_recipe, Tuple{T})
has_recipe(obj) = has_recipe(typeof(obj))

"""
    @jsxrecipe function f(obj::MyType; kwargs...)
        # return Vector{ElementSpec}
    end

Define a recipe for rendering `MyType` on a JSXGraph board.

The macro rewrites the function as a method of [`apply_recipe`](@ref),
dispatching on the annotated argument type. The function body must return
a `Vector{ElementSpec}`.

# Arguments
- The first positional argument **must** have a type annotation (e.g., `obj::MyType`)
- Additional keyword arguments are supported and forwarded by `apply_recipe`

# Example
```julia
struct Circle2D
    cx::Float64
    cy::Float64
    r::Float64
end

@jsxrecipe function f(c::Circle2D; color="black")
    center = ElementSpec(:point, c.cx, c.cy; visible=false)
    [center, ElementSpec(:circle, center, c.r; strokeColor=color)]
end
```

After definition, `apply_recipe(Circle2D(0, 0, 1))` returns the element specs,
and `has_recipe(Circle2D)` returns `true`.
"""
macro jsxrecipe(expr)
    # Accept either `function f(args...) ... end` or `f(args...) = ...`
    if !Meta.isexpr(expr, :function) && !Meta.isexpr(expr, :(=))
        error("@jsxrecipe expects a function definition, got $(typeof(expr))")
    end

    sig = expr.args[1]
    body = expr.args[2]

    if !Meta.isexpr(sig, :call)
        error("@jsxrecipe expects a simple function signature (no `where` clauses)")
    end

    # Validate: first positional argument must have a type annotation
    positional_args = filter(a -> !Meta.isexpr(a, :parameters), sig.args[2:end])
    if isempty(positional_args)
        error("@jsxrecipe function must have at least one positional argument with a type annotation")
    end

    first_arg = positional_args[1]
    if !(Meta.isexpr(first_arg, :(::)) && length(first_arg.args) == 2)
        error("The first argument of @jsxrecipe must have a type annotation, e.g., `obj::MyType`")
    end

    # Rewrite: replace function name with JSXGraphRecipesBase.apply_recipe
    new_args = copy(sig.args)
    new_args[1] = :(JSXGraphRecipesBase.apply_recipe)
    new_sig = Expr(sig.head, new_args...)

    new_func = Expr(:function, new_sig, body)

    return esc(new_func)
end

end # module JSXGraphRecipesBase
