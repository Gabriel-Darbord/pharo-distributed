"
I hold a part of an interval: only its bounds and its step travel.

	(DsIntervalPiece on: (1 to: 1000000)) label
"
Class {
	#name : 'DsIntervalPiece',
	#superclass : 'DsPiece',
	#instVars : [
		'interval'
	],
	#category : 'Distributed-Sources',
	#package : 'Distributed',
	#tag : 'Sources'
}

{ #category : 'instance creation' }
DsIntervalPiece class >> on: anInterval [

	^ self new
		  setInterval: anInterval;
		  yourself
]

{ #category : 'enumerating' }
DsIntervalPiece >> do: aBlock [

	interval do: aBlock
]

{ #category : 'accessing' }
DsIntervalPiece >> label [

	^ interval isEmpty
		  ifTrue: [ 'nothing' ]
		  ifFalse: [
				  '{1} to: {2}' format: {
						  interval first.
						  interval last } ]
]

{ #category : 'initialization' }
DsIntervalPiece >> setInterval: anInterval [

	interval := anInterval
]
