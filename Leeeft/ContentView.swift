import SwiftUI

struct ContentView: View {
    var body: some View {
        ExerciseListView()
    }
}

#Preview {
    ContentView()
        .environmentObject(WorkoutStore())
}
