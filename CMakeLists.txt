cmake_minimum_required(VERSION 3.20)
project(Faun VERSION 0.1.0 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_AUTOMOC ON)

find_package(Qt6 REQUIRED COMPONENTS Quick Qml QuickControls2 OpenGL Network Core5Compat)
find_package(PkgConfig REQUIRED)
pkg_check_modules(MPV REQUIRED IMPORTED_TARGET mpv)

if(QT_KNOWN_POLICY_QTP0004)
    qt_policy(SET QTP0004 NEW)
endif()

qt_add_executable(faun-app
    src/main.cpp
    src/AppContext.h src/AppContext.cpp
    src/PlexClient.h src/PlexClient.cpp
    src/Models.h
    src/Logging.h src/Logging.cpp
    src/VideoSurface.h src/VideoSurface.cpp
)

qt_add_qml_module(faun-app
    URI "com.faun.app"
    VERSION 1.0
    RESOURCE_PREFIX "/"
    QML_FILES
        qml/Main.qml
        qml/components/CastCrewRail.qml
        qml/components/DetailDiscoveryRails.qml
        qml/components/DetailHeader.qml
        qml/components/MediaRail.qml
        qml/components/MediaInfoTags.qml
        qml/components/PlayerOverlay.qml
        qml/components/PosterCard.qml
        qml/components/section/SectionCategoriesView.qml
        qml/components/section/SectionHeader.qml
        qml/components/section/SectionLibraryGrid.qml
        qml/components/section/SectionLibraryToolbar.qml
        qml/components/section/SectionRecommendedView.qml
        qml/components/section/SectionState.qml
        qml/pages/DetailRouterPage.qml
        qml/pages/EpisodeDetailPage.qml
        qml/pages/HomePage.qml
        qml/pages/HubDetailPage.qml
        qml/pages/MovieDetailPage.qml
        qml/pages/PersonDetailPage.qml
        qml/pages/ProviderDetailPage.qml
        qml/pages/ProviderItemDetailPage.qml
        qml/pages/SearchPage.qml
        qml/pages/SeasonDetailPage.qml
        qml/pages/SectionDetailPage.qml
        qml/pages/SettingsPage.qml
        qml/pages/ShowDetailPage.qml
        qml/pages/TrackDetailPage.qml
        qml/pages/AlbumDetailPage.qml
        qml/pages/CollectionDetailPage.qml
        qml/pages/PhotoDetailPage.qml
        qml/pages/PlaylistDetailPage.qml
    )

target_link_libraries(faun-app PRIVATE
    Qt6::Quick
    Qt6::Qml
    Qt6::QuickControls2
    Qt6::OpenGL
    Qt6::Network
    Qt6::Core5Compat
    PkgConfig::MPV
)

target_include_directories(faun-app PRIVATE src)
