"
I look for the weights that tell the most frequent kind of forest from the others by its measures. Each round goes down along the gradient of all points, by a step that becomes smaller with the root of the number of the round. The last weight stands alone: it belongs to no measure.

Nothing moves between the workers: each partition answers its part of the gradient.
"
Class {
	#name : 'DsLogisticRegression',
	#superclass : 'DsRounds',
	#instVars : [
		'weights',
		'round'
	],
	#category : 'Distributed-Checks-Rounds',
	#package : 'Distributed-Checks',
	#tag : 'Rounds'
}

{ #category : 'computing' }
DsLogisticRegression class >> gradientOf: points at: weights [
	"Answer the sum of the gradients of the points, and behind it their number. The last number of a point is what it should give, 0 or 1."

	| sums last |
	last := weights size.
	sums := Array new: last + 1 withAll: 0.0.
	points do: [ :point |
			| sum error |
			sum := weights at: last.
			1 to: last - 1 do: [ :index | sum := (weights at: index) * (point at: index) + sum ].
			error := 1.0 / (1.0 + sum negated exp) - (point at: last).
			1 to: last - 1 do: [ :index | sums at: index put: (point at: index) * error + (sums at: index) ].
			sums at: last put: (sums at: last) + error.
			sums at: last + 1 put: (sums at: last + 1) + 1 ].
	^ sums
]

{ #category : 'comparing' }
DsLogisticRegression >> expected [

	^ self spark: 'weights'
]

{ #category : 'running' }
DsLogisticRegression >> next [

	| current sums step |
	current := weights.
	sums := (data collectPartitions: [ :points | { (DsLogisticRegression gradientOf: points at: current) } ]) reduce: [ :a :b |
		        a + b ].
	round := round + 1.
	step := (self spark: 'step') / round sqrt.
	weights := weights - (sums allButLast * step / sums last)
]

{ #category : 'running' }
DsLogisticRegression >> numbers [

	^ weights
]

{ #category : 'running' }
DsLogisticRegression >> prepare [
	"The weight that stands alone begins with 1, because it does so in MLlib."

	round := 0.
	weights := (Array new: 10 withAll: 0.0) copyWith: 1.0
]

{ #category : 'running' }
DsLogisticRegression >> source [
	"Each measure as a part of the largest one of its kind."

	| scales |
	scales := (self spark: 'scales') asArray copyWith: 1.
	^ self points collect: [ :each | each with: scales collect: [ :measure :scale | measure / scale ] ]
]
