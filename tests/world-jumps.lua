-- The jump finder (a11y-world-jumps) on a made-up map: a ledge, a gap, and the far side where
-- the target stands.
local root=assert(arg[1])
local checks=0
local function check(ok,message) checks=checks+1; assert(ok,message) end
local J=assert(loadfile(root.."/lua/a11y-world-jumps.lua"))()
-- Ground x in [-10,10], z in [-10,10]: the near side z<=3, a gap 3<z<7, the far side z>=7 up
-- to 0.5 m higher. A wall at x>8 on the near side.
local function map(gapTo,farY)
    local grid={}
    function grid.heights(x,z)
        if math.abs(x)>10 or z<-10 or z>30 then return nil end
        if z>3 and z<gapTo then return nil end
        return {z>=gapTo and farY or 0}
    end
    function grid.blocked(x,y,z) return x>8 and z<=3 end
    return grid
end
local asked={}
local nav={}
function nav.from(p,goal) asked[#asked+1]=p; return p[3]>=7 and {reached=true,cost=1} or nil end
function nav.to(p) return p[3]<=3 and {reached=true,cost=math.abs(p[3])} or nil end
local from,goal={0,0,0},{0,0,20}
local jump,count=J.find(map(7,0.5),nav,from,goal)
check(jump and count>0,"a gap between the character and the target is found")
check(jump.takeoff[3]<=3 and jump.landing[3]>=7 and jump.gap>=4 and jump.gap<=6,
    "the jump leaves the near edge and lands on the far side: "..tostring(jump.gap))
check(math.abs(jump.landing[2]-0.5)<0.01 and jump.after.reached and jump.walk.reached,"its landing is on the far ground, both routes the game's")
check(math.abs(jump.takeoff[1])<=1.5,"the straightest jump toward the target is taken first: x "..tostring(jump.takeoff[1]))
-- Too far: a gap of 8 m is no jump.
check(J.find(map(12,0),nav,from,goal)==nil,"a gap wider than the jump is not offered")
-- Too high: the far side 2 m up.
check(J.find(map(7,2),nav,from,goal)==nil,"a far side higher than the jump's ceiling is not offered")
-- A drop is fine, a long fall is not.
check(J.find(map(7,-3),nav,from,goal)~=nil,"a jump down a few metres is offered")
check(J.find(map(7,-6),nav,from,goal)==nil,"a fall longer than the drop limit is not offered")
-- No route on from the landing: nothing.
local blind={from=function() return nil end,to=nav.to}
check(J.find(map(7,0),blind,from,goal)==nil,"a landing the game routes nowhere from is no way")
-- The target behind the character: no jump away from it.
asked={}
check(J.find(map(7,0),nav,from,{0,0,-9})==nil,"a jump that leads away from the target is not tried")
-- A wall is not a gap: ground on both sides with a blocked band between.
local wall={heights=function(x,z) return {0} end,blocked=function(x,y,z) return z>3 and z<5 end}
local anywhere={from=function() return {reached=true} end,to=function() return {reached=true} end}
check(J.find(wall,anywhere,from,goal)==nil,"a wall between is not a gap to jump")
-- The Blighted Village, 2026-12-13: the walk offered a 3 m jump from 80.25,9.40,449.50 to
-- 77.48,9.06,450.65. The grid's columns between read as a hole, since the rock's top stands
-- 1.6 m above the takeoff, but a rock face stood 0.64 m out; the game said "Path is
-- interrupted!" and nothing happened. These are the game's physics hits on the ray 1.5 m above
-- takeoff and landing (RaycastAll, mask 0xC10), as recorded there: the ray's start inside a
-- shape, and the rock face.
do
    local from={80.2514,10.8972,449.5031}
    local recorded={
        {position={80.25140380859375,10.897199630737305,449.50311279296875},normal={0.9180091619491577,0.11261425167322159,-0.38023290038108826}},
        {position={79.6635971069336,10.825092315673828,449.74658203125},normal={0.6450931429862976,0.0,-0.7641039490699768}},
    }
    local d=J.wallAcross(recorded,from)
    check(d and math.abs(d-0.64)<0.01,"the rock face before the Blighted Village landing is a wall, 0.64 m out: "..tostring(d))
    check(J.wallAcross({recorded[1]},from)==nil,"a ray's start inside a shape is no wall")
    check(J.wallAcross({{position={78.5,9.4,450.2},normal={0.1,0.99,0}}},from)==nil,"a floor under the ray is no wall")
    check(J.wallAcross(nil,from)==nil,"no hits, or none read, is no wall")
    -- In the search: a landing behind a wall is dropped, and does not hide one near it.
    local walls={}
    local g=map(7,0.5)
    function g.wall(a,b) walls[#walls+1]=b; return math.abs(b[1])<=1.5 end
    local jump,_,_,walled=J.find(g,nav,{0,0,0},goal)
    check(jump and math.abs(jump.landing[1])>1.5 and jump.walled>=1,
        "the straight jump behind a wall is passed over for one beside it: x "..tostring(jump and jump.landing[1]))
    local rays=0
    function g.wall() rays=rays+1; return true end
    local found,rayCount
    jump,found,_,walled,rayCount=J.find(g,nav,{0,0,0},goal)
    check(jump==nil and walled>0,"with walls everywhere, no jump: "..tostring(walled))
    -- Every candidate walled (a cliff, a cave rim): the rays are capped, and a jump beside one
    -- already walled costs none (review of 2026-12-18: 189 candidates, 189 rays in one frame).
    check(rays<=J.defaults.walls and rays==rayCount,"the wall rays stay within their cap: "..rays)
    -- This map has fewer candidates than the cap of 100 (review of #7, 2026-12-19); a smaller
    -- cap shows it holding.
    rays=0
    jump,found,_,walled,rayCount=J.find(g,nav,{0,0,0},goal,{walls=24})
    check(jump==nil and rays==24 and rayCount==24 and found>rays,
        "the wall rays are capped below the candidates: "..rays.." rays for "..found.." candidates")
    rays=0
    local spent={exhausted=function() return true end,from=nav.from,to=nav.to}
    check(J.find(g,spent,{0,0,0},goal)==nil and rays==0,"with the search's time spent no ray is asked")
end
-- A house in the gap, straight toward the target, with the open gap beside it (review of #7,
-- 2026-12-19): the grid reads the house's roof as a hole, as it read the Blighted Village rock,
-- and every ray across it strikes a wall. Tried in score order alone, the 24 rays ran out on
-- landings behind a house 8 m wide or more; landings are tried round the character first.
do
    local wide={}
    function wide.heights(x,z)
        if math.abs(x)>20 or z<-10 or z>30 then return nil end
        if z>3 and z<7 then return nil end
        return {z>=7 and 0.5 or 0}
    end
    function wide.blocked() return false end
    for _,width in ipairs({8,10,12,16}) do
        local rays=0
        -- Whether the ray from a to b passes over the house: |x| within half its width, z 4..6.
        function wide.wall(a,b)
            rays=rays+1
            for t=0,1,0.02 do
                local x,z=a[1]+(b[1]-a[1])*t,a[3]+(b[3]-a[3])*t
                if math.abs(x)<=width/2 and z>=4 and z<=6 then return true end
            end
            return false
        end
        local jump=J.find(wide,nav,{0,0,0},goal)
        check(jump and math.abs(jump.landing[1])>width/2 and jump.landing[3]>=7,
            "beside a house "..width.." m wide the jump is offered: x "..tostring(jump and jump.landing[1]))
        check(rays<=J.defaults.walls,"and within the rays' cap: "..rays)
    end
end
-- The gap test on its own, as the radar asks it at an edge: from the near edge straight across.
do
    local o={gapMin=2,gapMax=6,up=0.8,drop=4,hole=1.5}
    local landing,gap,hole=J.landingAcross(map(7,0.5),{0,0,3},0,1,o)
    check(landing and gap==4 and hole and math.abs(landing[2]-0.5)<0.01,"straight across, the far side 4 m away: "..tostring(gap))
    check(J.landingAcross(map(12,0),{0,0,3},0,1,o)==nil,"nothing within the Jump's reach is no landing")
    local _,_,wallHole=J.landingAcross(wall,{0,0,3},0,1,o)
    check(wallHole==false,"ground behind a wall is found, but with no hole between")
    local outside=function(x,z) return z>=8 end
    local _,past=J.landingAcross(map(7,0),{0,0,3},0,1,o,outside)
    check(past==5,"ground the caller rules out is passed over: "..tostring(past))
    -- With hazards known: ground between that is all hazard is a patch to jump over.
    local fire={heights=function() return {0} end,
        blocked=function(x,y,z) return z>3 and z<6 end,
        hazard=function(x,y,z) return z>3 and z<6 end}
    local land,g,h,over=J.landingAcross(fire,{0,0,3},0,1,o)
    check(land and g==3 and not h and over,"a 2 m patch of hazard with ground beyond: over it, no hole: "..tostring(g))
    local mixed={heights=fire.heights,blocked=function(x,y,z) return z>3.5 and z<6 end,hazard=function(x,y,z) return z>4.5 and z<6 end}
    local _,_,_,overMixed=J.landingAcross(mixed,{0,0,3},0,1,o)
    check(not overMixed,"safe ground between is no patch to jump over")
    local _,_,_,overPlain=J.landingAcross(map(7,0),{0,0,3},0,1,o)
    check(not overPlain,"without hazard reads nothing is a patch")
end
-- A wide shore with enough distinct landing points to exceed the first batch.
do
    local attempts=0
    local paths={to=nav.to,from=function()
        attempts=attempts+1
        if attempts==9 then return {reached=true} end
    end}
    local jump=J.find(map(7,0),paths,from,goal,{maxJumps=4,group=1})
    check(jump and jump.tried==9 and jump.jumps==1,"a ninth landing can still give a direct route")
end
-- Four gaps with a short walk on each island. The game can route only on one island at a time.
do
    local function island(p)
        local z=p[3]
        if math.abs(p[1])<=1 and z>=0 and z<=35 and z%8<=3 then return math.floor(z/8) end
    end
    local grid={heights=function(x,z) if island({x,0,z}) then return {0} end end,
        blocked=function() return false end}
    local function route(a,b)
        if island(a)==island(b) then return {reached=true,destination=b} end
    end
    local pauses=0
    local paths={from=route,to=function(p,start) return route(start,p) end,
        pause=function() pauses=pauses+1 end}
    local target={0,0,35}
    local first=J.find(grid,paths,from,target,{maxJumps=4})
    check(first and first.jumps==4 and island(first.landing)==1 and island(first.walk.destination)==0,
        "only the first jump and its own approach are returned for a four-jump crossing")
    check(island(first.next.landing)==2 and island(first.next.next.landing)==3
        and island(first.next.next.next.landing)==4 and not first.next.next.next.next,
        "the plan keeps only the successful crossings in order")
    check(pauses>0,"the search gives the host chances to pause")
    local nextJump=J.find(grid,paths,first.landing,target,{maxJumps=3})
    check(nextJump and nextJump.jumps==3 and island(nextJump.landing)==2,"the next search starts at the landing")
    local none,_,_,_,_,limited=J.find(grid,paths,from,target,{maxJumps=3})
    check(not none and limited,"a route beyond the remaining jumps is not started")
    local tried
    none,_,tried,_,_,limited=J.find(grid,paths,from,target,{maxJumps=4,totalTries=2})
    check(not none and tried==2 and limited,"all islands share the search limit")
    paths.to=function(p,start) if island(start)~=1 then return route(start,p) end end
    check(not J.find(grid,paths,from,target,{maxJumps=4}),"a blocked walk between two jumps rules out the crossing")
    paths.to=function(p,start) return route(start,p) end
    grid.wall=function(a,b) return island(a)==2 end
    check(not J.find(grid,paths,from,target,{maxJumps=4}),"a wall across a later jump rules out the first jump")
end
-- The only crossing is 23 metres east. The goal is north, and the first jump
-- takes the character farther east. The game confirms the route on from there.
do
    local reads=0
    local grid={heights=function(x,z)
        if x==0 and z==0 then reads=reads+1 end
        if math.abs(z)<=1 and (x>=0 and x<=23 or x>=27 and x<=30) then return {0} end
    end,blocked=function() return false end}
    local paths={to=function(p) return {reached=p[1]<=23,destination=p} end,
        from=function(p,to) return {reached=p[1]>=27 and to[3]==50} end}
    local target={0,0,50}
    local jump=J.find(grid,paths,from,target,{maxJumps=4,expand=true})
    check(jump and jump.takeoff[1]==23 and jump.landing[1]>=27,"the wider search finds a crossing away from the goal")
    check(reads==1,"the wider search resumes at the rim without flooding from the start again")
    check(not J.find(grid,paths,from,target,{maxJumps=4,expand=true,previous={27,0,0}}),
        "the return landing is skipped")
    paths.from=function() return {reached=false} end
    check(not J.find(grid,paths,from,target,{maxJumps=4,expand=true}),"a detour must lead to a verified route")
end
print("World jumps: "..checks.." jump finder checks passed")
