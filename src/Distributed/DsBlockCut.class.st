"
I spread pairs by what a block of the user answers for the key, an integer, modulo the number of partitions.

	DsBlockCut partitions: 8 block: [ :key | key // 1000 ]

Two of us are equal when their blocks surely do the same: the same selector, or blocks from the same place in the code whose variables had the same values when each of us was made. Nobody can say that of blocks from two places in the methods of classes. Two blocks of a Playground, which are in no class, are compared by their source.

I hold a copy of the block, with the values that its variables have when I am made, and without what ties it to its method. That method may hold the collection from which the user made this one, and all the history before it.

"
Class {
	#name : 'DsBlockCut',
	#superclass : 'DsCut',
	#instVars : [
		'function'
	],
	#category : 'Distributed-Exchange',
	#package : 'Distributed',
	#tag : 'Exchange'
}

{ #category : 'instance creation' }
DsBlockCut class >> partitions: anInteger block: aBlockOrSelector [

	^ (self partitions: anInteger)
		  setBlock: aBlockOrSelector;
		  yourself
]

{ #category : 'comparing' }
DsBlockCut >> = anObject [

	^ super = anObject and: [ self doesTheSameAs: anObject function ]
]

{ #category : 'private' }
DsBlockCut >> doesTheSameAs: anotherFunction [
	"A block that a program meets again is another object, with the same code."

	^ (function isBlock and: [ anotherFunction isBlock ])
		  ifTrue: [ DsBlockSnapshot new does: function theSameAs: anotherFunction ]
		  ifFalse: [ function = anotherFunction ]
]

{ #category : 'accessing' }
DsBlockCut >> function [
	"What the workers get of the block, or the selector."

	^ function
]

{ #category : 'comparing' }
DsBlockCut >> hash [

	^ super hash bitXor: (function isBlock
			   ifTrue: [ DsBlockSnapshot new hashOf: function ]
			   ifFalse: [ function hash ])
]

{ #category : 'accessing' }
DsBlockCut >> label [

	^ 'by key: ' , function distributedLabel
]

{ #category : 'accessing' }
DsBlockCut >> output [

	^ DsBlockOutput partitions: count function: function usesKey: true
]

{ #category : 'initialization' }
DsBlockCut >> setBlock: aBlockOrSelector [

	function := aBlockOrSelector distributedFunction
]
