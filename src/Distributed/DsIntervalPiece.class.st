"
I hold some elements of an interval, one after the other. Only the interval and their indexes travel.

	(DsIntervalPiece on: (0 to: 1 by: 0.1) indexes: (4 to: 7)) label

"
Class {
	#name : 'DsIntervalPiece',
	#superclass : 'DsPiece',
	#instVars : [
		'interval',
		'indexes'
	],
	#category : 'Distributed-Sources',
	#package : 'Distributed',
	#tag : 'Sources'
}

{ #category : 'instance creation' }
DsIntervalPiece class >> on: anInterval indexes: anotherInterval [
	"The second interval says which elements of the first one I hold."

	^ self new
		  setInterval: anInterval indexes: anotherInterval;
		  yourself
]

{ #category : 'enumerating' }
DsIntervalPiece >> do: aBlock [
	"Compute each element as the whole interval does. A shorter interval between two elements could lose the last one: a step that is a Float is rounded."

	| start step |
	start := interval first.
	step := interval increment.
	indexes first to: indexes last do: [ :index | aBlock value: start + (step * (index - 1)) ]
]

{ #category : 'accessing' }
DsIntervalPiece >> label [

	^ indexes isEmpty
		  ifTrue: [ 'nothing' ]
		  ifFalse: [
				  '{1} to: {2}' format: {
						  (interval at: indexes first).
						  (interval at: indexes last) } ]
]

{ #category : 'initialization' }
DsIntervalPiece >> setInterval: anInterval indexes: anotherInterval [

	interval := anInterval.
	indexes := anotherInterval
]
