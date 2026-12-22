# Town blockout research

The layout itself was researched and drawn separately; its data is in `town/town-plan.json`. These notes cover turning it into blocks.

- Godot skips objects out of view, and suggests MultiMesh for many identical objects ([Godot docs](https://docs.godotengine.org/uk/4.4/_sources/tutorials/performance/optimizing_3d_performance.rst.txt)). The plan's 347 houses come in 339 different sizes, so here all the blocks in each 64 m square are joined into one mesh instead.
- One level designer found a 5 m hallway too cramped for a third-person camera ([level design metrics](https://coreydelorenzo.squarespace.com/designblog/2019/6/22/level-design-metrics)). The plan's narrowest lanes are 3 m, so camera room was measured there. Running along all 32 streets, the camera sat 3.6 m back on almost all of the way. It came closest, 1.0 m, on Chapel Lane.
- Doors and windows are drawn on the fronts to give a sense of scale. Archways have 3.2 m of headroom.

## Doors, windows and glass

From the town thread, 22 December 2026.

- Early casements were iron and hung on pintles like a door. Elizabethan windows rarely had more than one opening light, and early leaded glass came in diamond panes ([Building Conservation](https://buildingconservation.com/articles/windowfurn/windowfurniture.htm)).
- Iron-framed windows with stained or clear leaded glass were mostly in churches and great houses ([Building Conservation](https://buildingconservation.com/articles/metalwin/metalw.htm)).
- Old glass was slightly green and uneven, with the greenest in outbuildings ([Building Conservation](https://buildingconservation.com/articles/histwindowglass/histwindowglass.html)).
- Our own choices: casements swing outwards, which church panel opens, and the pattern of coloured panes.

## Guildhall, inn and watch house

From the town thread, 23 December 2026. All three are structure only, without furniture.

- **Guildhall:** three street gables over an open market floor with a prison at one end, from [Much Wenlock](https://en.wikipedia.org/wiki/Much_Wenlock_Guildhall), and storeys that jut out on three sides, from [Thaxted](https://en.wikipedia.org/wiki/Thaxted_Guildhall).
- **Inn:** a carriage way into a yard, with open galleries leading to the chambers, from the [New Inn, Gloucester](https://historicengland.org.uk/listing/the-list/list-entry/1245714) and [The George, Norton St Philip](https://en.wikipedia.org/wiki/The_George_Inn,_Norton_St_Philip).
- **Watch house:** a stone tower with battlements on corbels, barred windows, and prisoners kept by rank on different floors, from [Hexham Old Gaol](https://gatehouse-gazetteer.info/English%20sites/2641.html). Watchmen held suspects until a justice saw them [in the morning](https://brewminate.com/keeping-watch-order-and-law-enforcement-in-late-medieval-and-early-modern-england/). Watch houses by that name date from 1642 on, so this one is an older gaol with a later use.
- **Doors and windows:** shutters hinged at the side or the top, and [sliding ones in grooves](https://buildingconservation.com/articles/shutters/shutters.htm). Shop windows whose upper shutter hooks up while the [lower one drops as a counter](https://www.buildinghistory.org/buildings/shops.shtml). [Four-centred arches, oriels, bays and mullions](https://en.wikipedia.org/wiki/Tudor_architecture). [Boarded, nailed and two-part doors](https://www.buildingconservation.com/articles/early-timber-doors/early-timber-doors.htm). [Oriels at Lavenham](https://britishlistedbuildings.co.uk/101037186-the-guildhall-lavenham). The ogee, trefoil, wheel and shouldered shapes are from general knowledge.
- **Our own ideas:** the goods hoist from the guildhall's market floor up through the treasury to the guilds' hall, the hidden way between two chambers in the inn, the listening closet between two cells, and the round attic windows that turn on a pin.

## Rooms of the church and its four houses

From the interiors thread, 23 December 2026. Set in the 1890s, with older pieces where a house would have kept them.

- **Convent life:** [the Old Convent, East Grinstead](https://www.countrylife.co.uk/architecture/the-old-convent-in-east-grinstead-the-religious-building-that-paved-the-way-for-the-arts-and-crafts-movement-220086), a [sisterhood's timetable of 1845](https://ia600402.us.archive.org/14/items/religiouscommuni00cameuoft/religiouscommuni00cameuoft.pdf), [a study of Anglican sisterhoods](https://etheses.whiterose.ac.uk/id/eprint/3501/1/327622.pdf), [a novitiate of 1902](https://anunslife.org/node/594).
- **Church:** [Dearmer on altars, 1899](https://anglicanhistory.org/dearmer/handbook/1899/chapter02.html), [Victorian fittings at Dunham](https://southwellchurches.nottingham.ac.uk/dunham-on-trent/hfitting.php), [Whitby St Mary and its ear trumpets](https://nycroblog.com/whitby-st-mary/).
- **Bell ringers:** [a social history](https://history.cccbr.org.uk/pdf/Chapter_13_Social_Aspects_of_Ringing_updated.pdf), [the ringing room](https://runningatower.cccbr.org.uk/docs/ringingroom/).
- **Maids:** [wash day](https://www.dockmuseum.org.uk/sites/default/files/1825814/2023-08/Washday%20blues%20loans%20box_teachers%20notes.pdf), [servants' rooms](https://nationaltrust.org.uk/discover/history/what-were-georgian-and-victorian-servants-rooms-like), [a general servant's timetable](https://chestofbooks.com/food/household/Woman-Encyclopaedia-1/General-Servant-s-Time-Table.html), [kitchens](http://www.victoriansociety.org.uk/advice/kitchens/), [storing apples](https://chestofbooks.com/gardening-horticulture/Commercial-Gardening-3/3-Storing-Apples.html).
- **Orphanage:** [first homes](https://childrenshomes.org.uk/WS/firsthome.shtml), [meals](https://hiddenlives.org.uk/activities/virtual_home/ground_floor/popup_dining_3.html), [belongings](https://hiddenlives.org.uk/blog/?p=288), [a school timetable of 1862](https://www.nationalarchives.gov.uk/education/resources/victorian-lives/industrial-school-timetable/), [the schoolroom](https://www.stmichaelsprimary.bournemouth.sch.uk/victorian-school-life/), [Noah's Ark toys](https://schools.salfordmuseum.com/resource/exploring-the-collection-noahs-ark/).
- **Our own idea, and easy to cut:** the seventeenth child. Sixteen children live in the orphanage, but seventeen places are laid. It lives only in a few descriptions and spare props.

## Many things in a room

- Draw calls and triangles cost a tablet the most, so everything standing still in a room is joined into one mesh, and only a piece that moves is drawn by itself. In the same view the nave went from 464 to 488 draws when it was furnished, and the refectory from 420 to 468.
- The Compatibility renderer lights a mesh with at most eight lamps and eight spotlights, unless a project setting raises that at a cost in speed ([Godot docs](https://docs.godotengine.org/uk/4.4/_sources/tutorials/3d/lights_and_shadows.rst.txt)). So at most ten flames are drawn in a building, and only the nearest three give light.
- In 53,280 looks from beside every piece of furniture, the camera ended up outside the room 2,825 times. It now also looks back from the far end, which finds the backs of windows, and asks for clear air beside it, which tells a ceiling from a beam. That left 3.
