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

## Draper, goldsmith, apothecary and bakery

From the town thread, 23 December 2026. The houses 17 to 20 on the north side of the market, structure only, without furniture.

- **Draper:** jettied timber framing from the [Ancient High House, Stafford](https://historicengland.org.uk/listing/the-list/list-entry/1212192) and the [Medieval Merchant's House, Southampton](https://en.wikipedia.org/wiki/Medieval_Merchant%27s_House), rows of windows for good light from [weavers' windows](https://en.wikipedia.org/wiki/Weavers%27_windows), and lights that slide sideways, the [Yorkshire sash](https://www.designingbuildings.co.uk/wiki/Yorkshire_sash).
- **Goldsmith:** an old stone house with round arches, from [Moyse's Hall](https://www.crsbi.ac.uk/view-item?i=15986) in Bury St Edmunds ([more on it](https://www.stedmunds.co.uk/lifestyle/moyses/archi6.html)) and the [Jew's House, Lincoln](https://en.wikipedia.org/wiki/Jew%27s_House) ([more on it](https://www.crsbi.ac.uk/view-item?i=15016)).
- **Apothecary:** [Tudor brickwork](https://buildingconservation.com/articles/tudor-brickwork/tudor-brickwork.htm) with a pattern in darker bricks, a [stepped gable](https://en.wikipedia.org/wiki/Stepped_gable), a drying loft like the [herb garret of St Thomas's](https://historicalromanceuk.blogspot.com/2016/01/the-1822-herb-garret-st-thomass.html), a [still room](https://en.wikipedia.org/wiki/Still_room), and [louvres worked by cords](https://yorkshiredictionary.york.ac.uk/words/louvre).
- **Bakery:** a [dragon beam](https://chestofbooks.com/home-improvement/furniture/English-Woodwork/The-Plan-Of-The-Early-Tudor-House-Part-3.html) under its corner, [pargeting](https://en.wikipedia.org/wiki/Pargeting) painted [Suffolk pink](https://inigo.com/almanac/what-is-suffolk-pink), [air slats that slide](https://archaeologydataservice.ac.uk/catalogue/adsdata/arch-501-1/dissemination/pdf/north_west/HFPC_north_west_55-65.pdf), and a [bread oven](https://mot.be/en/opzoeken/bakovens/geschiedenis/geschiedenis-van-de-bakoven).
- **Shop fronts:** [shops in medieval and Tudor London](https://archaeologydataservice.ac.uk/catalogue/adsdata/arch-4072-1/dissemination/pdf/LAMAS_Vol40_189-206_ShopAndOfficeInMedievalAndTudorLondon.pdf), [shutters](https://buildingconservation.com/articles/shutters/shutters.htm) and [early doors](https://www.buildingconservation.com/articles/early-timber-doors/early-timber-doors.htm).
- **Our own ideas:** the loft where cloth is judged by daylight, the strongroom that is reached through a chest, the herb garden on the roof, the wall of loaf doors, and a warm hiding place beside the oven behind loose bricks. The four trades are our choice too.

## The market

From the town thread, 23 December 2026. Its hours come from the routine of its forty people, who aren't in the game yet.

- **Hours and bells:** [Guildford, 1526 to 1535](https://clocks.ggy.bris.ac.uk/transcripts/market-regs/guildford), open from ten to two. [London, 1631](https://www.cambridge.org/core/product/0198D4880B7AA3834969CB15F1AE9992/core-reader), with two bells. [York](https://prod.british-history.ac.uk/node/29489), and [Beverley](https://prod.british-history.ac.uk/node/29554) with its keepers, bell and cleaner.
- **Which trades stood where:** Salisbury, [here](https://prod.british-history.ac.uk/node/34886) and [here](https://prod.british-history.ac.uk/node/34872), and [old extracts on markets](https://gutenberg.org/cache/epub/43667/pg43667-images.html).
- **Stalls, barrows and lights:** [Mayhew on Victorian street markets](https://dl.tufts.edu/teiviewer/parent/73666f96f/chapter/c4s7). For flags and booths, [a fair of about 1559](https://www.metmuseum.org/art/collection/search/337345).
- **The giant glove:** a sign that the fair is open, from [Exeter's Lammas Fair](https://exeter.gov.uk/leisure-and-culture/visitor-information/exeter-lammas-fair-procession).
- **Stocks:** last used in [1872](https://en.wikipedia.org/wiki/Stocks), so in the 1890s they are old, and people only sit beside them.
- **Kites:** [when they fly](https://tethys.pnnl.gov/sites/default/files/publications/Pfeiffer2022.pdf), and the [cloth in their nests](https://hawkandowltrust.org/learn-and-discover/about-birds-of-prey/red-kite).
- **Our own ideas:** the kite that takes a pie from the same stall, the slate numbers, and the stall of charms and curios.
- **What it costs to draw:** each row of stalls is joined into a few meshes, so all of it takes about 26 draws. The four houses took about 150 from the start of the game, more than half of them for shadows. A shadow has no paint, so now one mesh casts it for each part of a building. From five places on the square the town with the market and the houses takes 351 to 550 draws, and without them it took 395 to 567. Pictures taken both ways are the same in every pixel.

## Harbour office, great warehouse and fish hall

From the town thread, 24 December 2026. The buildings 6, 7 and 8 on The Quay, structure only, without furniture.

- **Harbour office:** the custom houses at [King's Lynn, 1683](https://historicengland.org.uk/listing/the-list/list-entry/1195414), [Exeter, 1680 to 1681](https://en.wikipedia.org/wiki/Custom_House,_Exeter) with its [warehouse](https://www.thewrennreport.co.uk/building/E60000301-cb5dc525-8e2b-43c0-b7ca-ee6bbcb5ddf2/custom-house-wharfinger-s-house-and-attached-warehouse), and [Weymouth](https://historicengland.org.uk/listing/the-list/list-entry/1272115). The open arcade of the [Harbour Office at Poole, 1822](https://historicengland.org.uk/listing/the-list/list-entry/1225363), and the [Harbour Master's Office at Greenwich](https://historicengland.org.uk/listing/the-list/list-entry/1079079).
- **Time ball:** [Deal, 1855](https://en.wikipedia.org/wiki/Deal_Timeball), with [its history](https://www.dealheritage.org.uk/wp-content/uploads/2026/08/Timeball-Tower.pdf), and [Greenwich, 1833](https://www.rmg.co.uk/collections/objects/rmgc-object-247981), which was wound up by hand.
- **Great warehouse:** in King's Lynn [Marriott's Warehouse](https://historicengland.org.uk/listing/the-list/list-entry/1212000), [Hanse House](https://historicengland.org.uk/listing/the-list/list-entry/1195393) and [one with its hoist wheel still in the roof](https://historicengland.org.uk/listing/the-list/list-entry/1195401). The half-round buttresses of the [Wool House in Southampton](https://historicengland.org.uk/listing/the-list/list-entry/1092060), the [North Warehouse at Gloucester](https://historicengland.org.uk/listing/the-list/list-entry/1245466), [Oyster Bay House](https://historicengland.org.uk/listing/the-list/list-entry/1240318) and the [Old Town Warehouse](https://historicengland.org.uk/listing/the-list/list-entry/1116391) at Faversham, and the [crane at Harwich, 1667](https://www.harwich-society.co.uk/maritime-heritage-trail/treadwheel-crane/), which men worked by walking in a wheel.
- **Fish hall:** the fish markets at [Weymouth, about 1855](https://historicengland.org.uk/listing/the-list/list-entry/1272114), [Exeter](https://www.historicengland.org.uk/listing/the-list/list-entry/1223047), [Bristol, with sliding iron gates](https://historicengland.org.uk/listing/the-list/list-entry/1202554), and [Plymouth, 1896](https://historicengland.org.uk/listing/the-list/list-entry/1386441), and Billingsgate in London ([MIT Press](https://thereader.mitpress.mit.edu/?p=15512), [Victorian Web](https://victorianweb.org/art/architecture/jones/1.html)).
- **Ice and smoke:** the ice houses at [Berwick, a vault with two doors](https://historicengland.org.uk/listing/the-list/list-entry/1396572), and [Great Yarmouth](https://historicengland.org.uk/listing/the-list/list-entry/1096794), the smokehouse at [Craster](https://historicengland.org.uk/listing/the-list/list-entry/1486186) and the [Tower Curing Works](https://historicengland.org.uk/listing/the-list/list-entry/1096791) at Great Yarmouth.
- **Our own ideas:** look-out, harbour light and time ball in one piece on the office's roof, with windows that sink into the wall. The cask in the warehouse's vault that is a door. One rope for all the slats in the fish hall's roof.
- **What it costs to draw:** 41 to 103 draws more than the plain blocks: along the quay 344 instead of 257 from the east, in front of the warehouse and the fish hall 658 instead of 569, and inside the goods floor 745 instead of 654. About half of that is finished buildings further off, which the houses in between mostly hide. The church and the castle take 92 draws each.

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
