import Foundation

/// Themed sticker sets of ten. Completing one earns its title.
enum StickerCollections {
    static let all: [StickerCollection] = [
        .init(id: "predators", name: "야생 맹수", halfTitle: nil, title: "레인저",
              stickerIDs: ["lion", "tiger", "leopard", "cheetah", "wolf", "fox", "brown_bear", "polar_bear", "panda", "gorilla"]),
        .init(id: "giants", name: "초원과 거구", halfTitle: nil, title: "트래커",
              stickerIDs: ["african_elephant", "giraffe", "zebra", "rhino", "hippopotamus", "horse", "bison", "camel", "red_deer", "moose"]),
        .init(id: "friends", name: "농장과 숲 친구들", halfTitle: nil, title: "목장주",
              stickerIDs: ["cow", "pig", "sheep", "rabbit", "squirrel", "koala", "kangaroo", "llama", "raccoon", "boar"]),
        .init(id: "skyancient", name: "하늘과 고대 생물", halfTitle: nil, title: "고생물학자",
              stickerIDs: ["eagle", "owl", "penguin", "flamingo", "parrot", "trex", "triceratops", "stegosaurus", "crocodile", "ostrich"]),
        .init(id: "ocean", name: "바다 생물", halfTitle: nil, title: "해양학자",
              stickerIDs: ["blue_whale", "orca", "great_white", "dolphin", "whale_shark", "octopus", "jellyfish", "sea_turtle", "manta", "crab"]),
        .init(id: "daily", name: "일상 탈것", halfTitle: nil, title: "드라이버",
              stickerIDs: ["bicycle", "motorcycle", "scooter", "sedan", "sports_car", "suv", "pickup", "taxi", "police_car", "ambulance"]),
        .init(id: "trucks", name: "버스와 트럭", halfTitle: nil, title: "운전기사",
              stickerIDs: ["school_bus", "double_decker", "fire_truck", "semi_truck", "garbage_truck", "cement_mixer", "dump_truck", "tow_truck", "tractor", "tram"]),
        .init(id: "machines", name: "중장비", halfTitle: nil, title: "엔지니어",
              stickerIDs: ["bulldozer", "excavator", "wheel_loader", "road_roller", "forklift", "mobile_crane", "monster_truck", "combine", "pump_truck", "street_sweeper"]),
        .init(id: "fleet", name: "전차와 선박", halfTitle: nil, title: "함장",
              stickerIDs: ["tank", "apc", "aircraft_carrier", "battleship", "submarine", "container_ship", "cruise_ship", "sailboat", "speedboat", "tugboat"]),
        .init(id: "flight", name: "하늘과 철도, 우주", halfTitle: nil, title: "파일럿",
              stickerIDs: ["jet_airliner", "fighter_jet", "helicopter", "biplane", "hot_air_balloon", "blimp", "steam_locomotive", "bullet_train", "rocket", "space_shuttle"]),
    ]
}
