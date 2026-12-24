"
I look for the centers of eight groups of points. In each round, each point goes to its nearest center, and each center to the middle of its points. The first centers come from the file with the answer of Spark.

Nothing moves between the workers: each partition answers a sum and a count for each center.
"
Class {
	#name : 'DsKMeans',
	#superclass : 'DsRounds',
	#instVars : [
		'centers'
	],
	#category : 'Distributed-Checks-Rounds',
	#package : 'Distributed-Checks',
	#tag : 'Rounds'
}

{ #category : 'computing' }
DsKMeans class >> nearestTo: point in: centers [

	| nearest smallest |
	nearest := 1.
	smallest := Float infinity.
	1 to: centers size do: [ :which |
			| center distance |
			center := centers at: which.
			distance := 0.0.
			1 to: point size do: [ :index |
					| difference |
					difference := (point at: index) - (center at: index).
					distance := difference * difference + distance ].
			distance < smallest ifTrue: [
					smallest := distance.
					nearest := which ] ].
	^ nearest
]

{ #category : 'computing' }
DsKMeans class >> sumsOf: points around: centers [
	"Answer, for each center, the sum of the points that are nearer to it than to the others, and behind it their number."

	| sums |
	sums := centers collect: [ :each | Array new: each size + 1 withAll: 0.0 ].
	points do: [ :point |
			| sum |
			sum := sums at: (self nearestTo: point in: centers).
			1 to: point size do: [ :index | sum at: index put: (sum at: index) + (point at: index) ].
			sum at: sum size put: sum last + 1 ].
	^ sums
]

{ #category : 'comparing' }
DsKMeans >> expected [

	^ (self spark: 'centers') flatCollect: [ :each | each ]
]

{ #category : 'running' }
DsKMeans >> next [
	"A center without points stays."

	| around sums |
	around := centers asArray.
	sums := (data collectPartitions: [ :points | { (DsKMeans sumsOf: points around: around) } ]) reduce: [ :a :b |
		        a with: b collect: [ :one :other | one + other ] ].
	centers := around with: sums collect: [ :center :sum |
			           sum last = 0
				           ifTrue: [ center ]
				           ifFalse: [ sum allButLast / sum last ] ]
]

{ #category : 'running' }
DsKMeans >> numbers [

	^ centers flatCollect: [ :each | each ]
]

{ #category : 'running' }
DsKMeans >> prepare [

	centers := (self spark: 'starts') collect: [ :center | center asArray collect: [ :each | each asFloat ] ]
]

{ #category : 'running' }
DsKMeans >> source [

	^ self points collect: [ :each | each first: 10 ]
]
