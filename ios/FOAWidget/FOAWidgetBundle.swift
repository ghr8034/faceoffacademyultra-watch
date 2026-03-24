import WidgetKit
import SwiftUI

@main
struct FOAWidgetBundle: WidgetBundle {
    var body: some Widget {
        FOAWidget()
        FOAReminderWidget()
    }
}
